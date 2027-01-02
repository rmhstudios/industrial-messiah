## The fights of the four captains.
extends "res://scripts/data/holds.gd"

## The fights of the captains, see the part `captains`. hp: for one person, crew: share more for each further one. step: m/s, turn: rad/s, size: metres round him that walls
## and posts keep clear. acts: len: seconds, hit: after its beginning, shape: ["arc", metres, half angle] | ["line", metres, half width] | ["ring", metres, m/s] |
## ["spot", metres], high: what gets under or over it, guard, parry: whether that holds it, next: seconds to the following one of the row, step: metres he comes nearer
## first, stuck: the weapon stays in the ground after the last of them. rows: [weight, near, far, acts], raged: what an act becomes at half health (`rage`).
## behind, grab: what meets whoever stays at his back, or behind a guard, `near` him for so many seconds. weak: harm while stuck. resist: seconds after a stagger
## in which no parry staggers him. rest: seconds between rows. stop: how near he walks up.
const CAPTAINS := {
	og = {hp = 5500.0, crew = 0.75, step = 2.2, turn = 1.6, size = 1.1, rage = 0.5, weak = 1.5, resist = 4.0, rest = 1.4, stop = 3.5, near = 6.0,
		behind = "stamp", behind_after = 2.0, grab = "hand", guard_after = 2.5,
		acts = {
			sweep1 = {len = 1.1, hit = [0.9], shape = ["arc", 5.0, 1.75], high = "low", guard = false, parry = false, dmg = 28.0, next = 1.1},
			sweep2 = {len = 1.8, hit = [0.7], shape = ["arc", 5.0, 1.75], high = "breast", guard = true, parry = true, dmg = 30.0, next = 1.8},
			great = {len = 1.8, hit = [1.4], shape = ["line", 7.0, 0.9], high = "all", guard = false, parry = false, dmg = 60.0, next = 1.8, stuck = true},
			great3 = {len = 1.6, hit = [1.1], shape = ["line", 11.0, 0.9], high = "all", guard = false, parry = false, dmg = 45.0, next = 1.6, step = 2.0, stuck = true},
			stamp = {len = 2.2, hit = [1.1], shape = ["ring", 7.0, 9.0], high = "ground", guard = false, parry = false, dmg = 25.0, next = 2.2},
			hand = {len = 2.4, hit = [1.5], shape = ["arc", 4.2, 0.5], high = "all", guard = false, parry = true, dmg = 35.0, next = 2.4},
			sit = {len = 5.0}, rise = {len = 3.0}, walk = {len = 0.0}, stuck = {len = 3.0}, free = {len = 1.0}, rage = {len = 2.0}, stagger = {len = 2.2}, fall = {len = 4.0}},
		rows = [[3.0, 0.0, 5.0, ["sweep1", "sweep2"]], [1.0, 0.0, 5.0, ["sweep1", "sweep2", "great"]], [2.0, 2.0, 7.0, ["great"]]],
		raged = {great = ["great3", "great3", "great3"]}},
	## Tubal-cain: the measure of the forge. heat: seconds his hammer stays hot, cold: from one heating to the next, fire: seconds and metres of what it leaves,
	## wet: seconds the anvil is useless with water on it, pour: times each may water it in one fight. See parts/captains/tubal.gd.
	tubal = {hp = 5500.0, crew = 0.75, step = 2.4, turn = 1.8, size = 0.9, rage = 0.5, weak = 1.5, resist = 4.0, rest = 1.1, stop = 3.0, near = 5.0,
		behind = "spin", behind_after = 2.0, grab = "beat1", guard_after = 2.5, heat = 25.0, cold = 14.0, fire = [4.0, 1.3], wet = 20.0, pour = 3, knocks = 8, angry = 1.2,
		acts = {
			beat1 = {len = 1.3, hit = [0.7], shape = ["arc", 4.2, 0.9], high = "all", guard = false, parry = false, dmg = 22.0, next = 0.9, step = 0.8},
			beat2 = {len = 1.3, hit = [0.7], shape = ["arc", 4.2, 0.9], high = "all", guard = false, parry = false, dmg = 22.0, next = 0.9, step = 0.8},
			beat3 = {len = 1.5, hit = [0.7], shape = ["arc", 4.6, 1.6], high = "low", guard = false, parry = false, dmg = 24.0, next = 1.4, step = 0.8},
			beat4 = {len = 2.0, hit = [1.0], shape = ["arc", 4.4, 0.8], high = "all", guard = true, parry = true, dmg = 36.0, next = 2.0, step = 0.8},
			hot1 = {len = 1.3, hit = [0.7], shape = ["arc", 4.2, 0.9], high = "all", guard = false, parry = false, dmg = 24.0, next = 0.9, step = 0.8},
			hot2 = {len = 1.3, hit = [0.7], shape = ["arc", 4.2, 0.9], high = "all", guard = false, parry = false, dmg = 24.0, next = 0.9, step = 0.8},
			hot3 = {len = 1.5, hit = [0.7], shape = ["arc", 4.6, 1.6], high = "low", guard = false, parry = false, dmg = 26.0, next = 1.4, step = 0.8},
			hot4 = {len = 2.0, hit = [1.0], shape = ["arc", 4.4, 0.8], high = "all", guard = false, parry = false, dmg = 36.0, next = 2.0, step = 0.8},
			spin = {len = 2.0, hit = [1.0], shape = ["arc", 4.0, 3.15], high = "low", guard = false, parry = false, dmg = 24.0, next = 2.0},
			tongs = {len = 1.8, hit = [1.1], shape = ["line", 18.0, 0.7], high = "all", guard = false, parry = true, dmg = 24.0, next = 1.8},
			charge = {len = 2.4, hit = [1.0], shape = ["line", 10.0, 1.1], high = "all", guard = false, parry = false, dmg = 40.0, next = 2.4},
			fire = {len = 0.0, guard = false, parry = false, dmg = 7.0},
			sit = {len = 5.0}, rise = {len = 3.0}, walk = {len = 0.0}, fetch = {len = 0.0}, heat = {len = 3.0}, rung = {len = 2.5}, rage = {len = 2.0}, stagger = {len = 2.2}, fall = {len = 4.0}},
		rows = [[3.0, 0.0, 5.5, ["beat1", "beat2", "beat3", "beat4"]], [1.5, 3.5, 10.0, ["charge"]], [2.0, 6.0, 22.0, ["tongs"]]],
		raged = {}},
	## Nimrod keeps his distance. A line with a fourth number is an arrow: metres a second, so it takes its time. `rain` falls where his way says, `leap` is his jump back.
	nimrod = {hp = 3800.0, crew = 0.75, step = 2.6, turn = 2.4, size = 0.7, rage = 0.5, weak = 1.5, resist = 4.0, rest = 1.0, stop = 15.0, near = 6.0,
		behind = "", behind_after = 1e9, grab = "", guard_after = 1e9, close = 5.0, leap = 8.0, leap_wait = 6.0, reach = 4.5, back = 12.0,
		rain_r = 2.0, rain_after = 1.2, rain_wait = 3.5,
		hunt_wait = 2.4, hunt_fly = 1.0, pinned = 1.7, shove = 0.2,
		acts = {
			mark = {len = 1.2, next = 1.2, aim = 8.0},
			arrow1 = {len = 1.0, hit = [0.45], shape = ["line", 32.0, 0.55, 90.0], high = "all", guard = true, parry = true, dmg = 20.0, next = 0.8, aim = 8.0},
			arrow2 = {len = 0.8, hit = [0.25], shape = ["line", 32.0, 0.55, 90.0], high = "all", guard = true, parry = true, dmg = 20.0, next = 0.6, aim = 8.0},
			arrow3 = {len = 1.5, hit = [0.7], shape = ["line", 32.0, 0.55, 90.0], high = "all", guard = true, parry = true, dmg = 30.0, next = 1.1, aim = 8.0},
			long = {len = 2.8, hit = [2.0], shape = ["line", 32.0, 0.8, 60.0], high = "all", guard = false, parry = false, dmg = 55.0, next = 2.8, aim = 8.0},
			rain = {len = 1.6, hit = [0.7], dmg = 25.0},
			hunt = {len = 1.0, guard = true, parry = false, dmg = 10.0},
			staff1 = {len = 1.0, hit = [0.7], shape = ["arc", 3.4, 1.4], high = "breast", guard = true, parry = true, dmg = 22.0, next = 1.0},
			staff2 = {len = 1.1, hit = [0.7], shape = ["arc", 3.4, 1.6], high = "low", guard = false, parry = false, dmg = 24.0, next = 1.1},
			push = {len = 1.4, hit = [0.8], shape = ["line", 3.6, 1.0], high = "all", guard = true, parry = false, dmg = 18.0, next = 1.4},
			leap = {len = 0.9}, sit = {len = 5.0}, rise = {len = 3.0}, walk = {len = 0.0}, stuck = {len = 2.0}, free = {len = 0.6}, rage = {len = 2.0}, stagger = {len = 2.2}, fall = {len = 4.0}},
		rows = [[3.0, 0.0, 5.0, ["staff1", "staff2", "push"]], [4.0, 4.0, 32.0, ["mark", "arrow1", "arrow2", "arrow3"]], [2.0, 7.0, 32.0, ["long"]]],
		raged = {arrow1 = ["arrow1", "arrow2", "arrow1"]}},
	## answer: what a quick blow (`quick` harm at most) gets while his left blade is ready, which takes `turned` of it, and `lowered` seconds after it nothing is ready. shade: a shrouded one's blow
	agag = {hp = 4200.0, crew = 0.75, step = 2.4, turn = 2.6, size = 0.55, rage = 0.5, weak = 1.5, resist = 4.0, rest = 1.3, stir = 0.8, stop = 2.4, near = 4.0, quick = 27.0, turned = 0.25, lowered = 4.0, up = 20.0,
		behind = "three", behind_after = 2.0, grab = "thrust", guard_after = 3.0,
		acts = {
			one = {len = 0.85, hit = [0.6], shape = ["arc", 3.0, 1.4], high = "all", guard = true, parry = false, dmg = 18.0, next = 0.85},
			two = {len = 1.5, hit = [0.45], shape = ["arc", 3.0, 1.4], high = "all", guard = true, parry = false, dmg = 18.0, next = 1.5},
			three = {len = 1.2, hit = [0.8], shape = ["arc", 3.0, 3.15], high = "all", guard = false, parry = true, dmg = 34.0, next = 1.2, stuck = true},
			thrust = {len = 2.0, hit = [1.3], shape = ["line", 6.5, 0.7], high = "all", guard = false, parry = false, dmg = 45.0, next = 2.0, aim = 1.0},
			answer = {len = 1.1, hit = [0.5], shape = ["arc", 3.2, 1.0], high = "all", guard = true, parry = true, dmg = 16.0, next = 1.1},
			shade = {len = 1.2, hit = [0.7], shape = ["arc", 3.0, 0.9], high = "all", guard = true, parry = true, dmg = 8.0, next = 1.2},
			sit = {len = 5.0}, rise = {len = 3.0}, walk = {len = 0.0}, stuck = {len = 1.6}, free = {len = 0.4}, rage = {len = 2.0}, stagger = {len = 2.2}, fall = {len = 4.0}},
		rows = [[3.0, 0.0, 3.6, ["one", "two", "three"]], [1.0, 0.0, 3.6, ["one", "two", "thrust"]], [2.0, 2.8, 8.0, ["thrust"]]],
		raged = {}},
}
