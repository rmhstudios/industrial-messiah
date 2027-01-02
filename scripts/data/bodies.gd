## What bodies can do on foot and in water, and what of a building is in their way.
extends "res://scripts/data/world.gd"

## What feet can do, in metres and seconds, read by native/src/gait.rs and `Player`. A speed is never capped, only what each move adds.
const DIG_LEAVE := 1.5   ## metres: digging that was only pressed for ends when you get this far from where it began, see Settings.v.dig_press
const GAIT := {
	fall = 19.0,                                       ## the pull of the ground, `Player.G`
	friction = 6.5, stop = 2.0, accel = 11.0,          ## share of its speed a foot loses in a second; below `stop` it loses as much as there. How many times its top speed it gains in one
	crest = 1.6, crest_from = 10.0,                    ## faster than this one flies over a hill that falls away quicker than so many times the pull of the ground
	air = 5.0, sway = 0.7,                             ## in the air: how many times the top speed is gained in a second, but never more than `sway` along the wish. So only turning gains
	stray = 4.6, stray_push = 14.0, thrown = 6.0,      ## slower than `stray` there is more say in the air. How much of one there is after the palm catapult
	jump = 6.8, early = 0.10, air_jump = 6.8, edge = 0.10, ## up; how long before the feet touch a press still counts; up by the second jump, out of the air; how long past an edge there still is a jump
	slide_from = 6.0, slide_to = 4.0, slide_push = 2.0, slide_most = 11.0, slide_rest = 1.5,   ## speeds at which a slide begins and ends, what it gives once in so many seconds and up to where
	slide_rub = 1.0, slide_drag = 0.25, slide_turn = 0.9,   ## what it loses in a second: metres a second, and that share of its speed. Radians a second it can be steered
	breaths = 3, breath = 4.5,                         ## what dashes and jumps in the air are paid with, one each, and seconds until another is back
	dash = 14.7, dash_time = 0.57, air_dash = 17.0, air_time = 0.495,   ## how fast and how long on the ground and in the air, 8 m each
	dash_ease = 0.12, dash_least = 8.2, air_least = 10.0, dash_keep = 0.85, unhurt = 0.42,   ## the last part of it in which it wears off, the least speed after it from the ground and from the air, what a jump out of it keeps, how long one is unhurt
	floor = 0.70, ramp = 0.38,                         ## what of the way out of the ground points up: from here on one stands, from here on one glides, below it is a wall
	surf_from = 9.0, surf_least = 3.5, surf_push = 48.0,   ## who runs into a ramp faster than this glides up it, who is slower than that stands. The pull of the keys on it
	wall_from = 5.0, wall_time = 1.75, wall_free = 0.8, wall_top = 9.5, wall_push = 12.0,   ## speed along a wall that is needed, how long it holds, how long without falling, up to which speed the feet push and how hard
	wall_out = 5.0, wall_up = 6.8, kick = 0.5, wall_again = 0.8, reach = 0.8,   ## a jump off it. What it costs without running, but for the first of a flight. Walls that face nearly the same way (the cosine) are one. Metres to it
	vault = Vector2(0.55, 2.4), vault_time = Vector2(0.25, 0.45), vault_out = 4.0,   ## how high something is that one climbs in one go, how long that takes, the least speed after it
	climb = 3.0, climb_run = 1.6, climb_ease = 14.0,   ## m/s hand over hand, how many times that in a hurry, how soon the hands stop what one comes with
	climb_cost = 0.2, climb_haste = 0.5, climb_hold = 0.05,   ## breaths a second it takes, in a hurry, and only to hold on to what is built. Rock has holds: there one gets breath back
	climb_least = 0.5, climb_tired = 0.6,              ## the breath it takes to get hold of what is built. Without any one falls off it, and in rock has this share of the speed left
	climb_from = 0.36, climb_to = 0.5, climb_tall = 2.0, climb_catch = 2.0, climb_reach = 1.15,   ## what of the way out of rock points up at most where walking becomes climbing, and where it ends, how much higher than the feet it has to be close ahead. m/s up below which a leap ends in a grip. Metres the arms reach from one hold to the next
	wade = 0.25, wade_drag = 4.0,                      ## deeper water brakes
	brace = 0.1,                                       ## what is left of a stream's push on whoever crouches in it
}
## The same body in deep water, read by the same two.
const SWIM := {
	pace = 3.6, run = 5.0,                             ## m/s one swims, and in a hurry. Whoever is heavy or carries somebody has only the first
	drag = 1.0, stop = 2.5, stroke = 3.0,              ## share of the speed beyond that which the water takes in a second, whatever the keys say, and of the rest without a key. How many times its top speed a body gains in one
	eyes = 1.15, foot = 0.15,                          ## from the feet to the surface of whoever rests at the top, as in the flood. How much deeper than others somebody wades whose feet have found a bank
	bob = 0.8, hold = 0.3,                             ## seconds the water takes to stop a fall and turn it, for who may dive and for who is held at the top. As long it takes with whoever is too high
	float = 4.0, rise = 0.7,                           ## m/s it carries up at most after a fall, and whoever dived and does nothing
	surge = 13.0, surge_time = 0.42,                   ## a dash in the water, how fast and how long
	near = 0.2, stay = 0.25, leap = 7.5, out = 4.2,    ## metres under the top from which one leaps out, seconds one is in the water before that, how fast upwards, and the speed upwards that takes one out by itself
	head = 1.7,                                        ## water deeper than this closes over a raider, who then strikes nobody
	eye = 0.12, cross = 0.08,                          ## metres no eye comes nearer to the surface, seconds from one side of it to the other
}
## How fast legs go, read by `Player`. walk, run, sneak: m/s. sand, guarded, laden, spear_set: share of that speed left on loose ground, with the guard up or
## a blow under way, during a heavy blow, panning or kneeling, and behind a set spear. wading: share that knee-deep water takes. river: share of a river's
## push that reaches the body. belt: times a stream's speed it pushes. uphill: how much a metre of rise within the next metre slows.
const PACE := {walk = 4.6, run = 8.2, sneak = 2.1, sand = 0.88, wading = 0.42, river = 0.6, belt = 10.0, uphill = 1.1,
	guarded = 0.55, laden = 0.25, spear_set = 0.1}
const CATAPULT := {ahead = 40.0, up = 26.0}   ## m/s the palm catapult throws you with
const DISMOUNT := {ahead = 11.0, up = 7.0}    ## m/s one leaps off a serpent with
const CRAWL := {road = 9.5, digging = 4.2, giant_digging = 0.35}   ## m/s a harvester drives and digs, and what is left of a giant's pace while it digs
const PLANT := {ahead = 1.7, kneel = 1.05, stands = 0.42, mend = 0.9}   ## a ram's horn goes in so many metres ahead. Seconds of the kneeling, what is left of it when the horn stands, and of kneeling to mend
const BUILD_REACH := 60.0   ## metres from your body to where you may build, as Sim.construction.build has it
## Metres within which something is offered: a machine to get into, a wreck, a serpent (times its girth), the stores at home, and how far the eye reaches.
const OFFER := {machine = 5.0, wreck = 9.0, serpent = 24.0, stores = 6.0, sight = 140.0}
const EGG := {rhythm = 60.0, box = 20.0}   ## seconds of two secrets
## How tall a building is to someone walking into it.
const TOP := {
	airfield = 0.3,
	altar = 1.7,
	assembler = 3.1,
	bakehouse = 3.4,
	barracks = 3.6,
	beacon = 0.12,
	bed = 0.55,
	belt1 = 0.32,
	belt2 = 0.32,
	belt3 = 0.32,
	catapult = 0.35,
	cord = 4.5,
	crate = 2.1,
	derrick = 0.35,
	dock = 0.4,
	field = 0.7,
	fold = 1.3,
	garage = 8.2,
	generator = 2.4,
	grove = 3.6,
	harbour = 0.6,
	harpoon = 1.6,
	hive = 1.7,
	hoist = 1.4,
	hub = 7.0,
	jacob = 0.66,
	jetty = 0.5,
	lampstand = 2.0,
	law = 2.3,
	mast = 7.0,
	miner = 2.2,
	nest = 0.9,
	pad = 0.25,
	pillar = 2.7,
	port = 1.5,
	pot = 2.25,
	potter = 4.2,
	rack = 2.3,
	reactor = 6.0,
	refinery = 3.1,
	repair = 3.0,
	rod = 6.4,
	sandpump = 2.0,
	seine = 2.0,
	seller = 0.4,
	shack = 2.7,
	shaft = 0.5,
	shrine = 0.7,
	silo = 6.0,
	smelter = 2.6,
	solar = 1.4,
	sorter = 1.3,
	splitter = 0.5,
	statue = 3.0,
	stop = 0.34,
	study = 2.9,
	table = 0.9,
	temple = 1.0,
	tent = 2.2,
	thumper = 2.0,
	track = 0.12,
	tunnel = 1.1,
	turbine = 1.0,
	turret = 2.0,
	vineyard = 2.0,
	wall = 2.9,
	windtrap = 6.4,
	workshop = 3.1,
	worm_pen = 2.4,
}

## What of a building is in the way of a body, see scripts/client/solid.gd: the part `body` of its model, and these, which move only within their
## own shape. Rotors, arms and bows that sweep about are not.
const BODY := ["derrick/drill", "miner/drill", "thumper/ram", "turret/head", "garage/gate", "seller/shaft"]
## Materials one walks through. all: in every model. some: model/material, where it is a flower, a feather, a flag or a flame. thin: only those
## pieces of it that are as thin as a leaf.
const SOFT := {all = ["leaf", "leafcrown", "leafdark", "leafgold", "blossom", "bloom", "petal", "petalwhite", "frond", "bough", "boughrose", "halo", "flame", "water", "spice"],
	some = ["airfield/glow", "airfield/white", "dock/lilac", "dock/peach", "dock/white", "generator/glow", "mast/cloth2", "mast/hull", "mast/sail", "reactor/glow", "shack/sail", "shack/white", "statue/sail", "statue/sun", "statue/white", "turret/lilac", "turret/peach", "turret/white",
		"field/tawny", "field/duck", "field/eye", "vineyard/gut", "vineyard/hull2", "hive/hull2", "hive/lilac", "table/band"],
	thin = ["stem", "statue/lilac"]}

## What hurts a person, and what heals.
const HEAL := 6.0   ## health a second that comes back by itself
const HALO_MOST := 60.0   ## what a halo takes before it is spent
const HALO_BACK := 12.0   ## of it that comes back in a second
const SIFT_MOST := 5.0   ## what a hand sifter takes of a patch at once
const HUB_INSIDE := 6.0   ## metres from the middle of an old hub within which one is indoors
const BLOCK_ARC := 1.3   ## radians to either side of where one looks that a raised guard covers
const PARRY_WINDOW := 0.28   ## seconds after raising it within which a blow is parried
const BLOCKED := 0.25   ## share of a blow that comes through a guard
const HALO_STOPS_MELEE := 25.0   ## a blow by hand goes through a halo from this much harm on
const HURT_REST := 6.0   ## seconds after a blow until health comes back
