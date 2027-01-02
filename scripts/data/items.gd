## Goods and how they are made, what hands can carry and do without machines, and how a number is written.
extends "res://scripts/data/bodies.gd"

## The guild ship only really wants spice: machine parts have shallow markets on purpose.
## value = base market price. depth = units sold before the price has dropped by ~63 %.
const ITEMS := {
	raw_spice = {name = "Raw manna", value = 2.0, depth = 1500.0, color = Color("f2a25c"), stack = 200},
	ore_fe = {name = "Iron ore", value = 0.5, depth = 300.0, color = Color("c98a7c"), stack = 200},
	ore_cu = {name = "Copper ore", value = 0.5, depth = 300.0, color = Color("6cc2a4"), stack = 200},
	sand = {name = "White sand", value = 0.2, depth = 300.0, color = Color("f4e0b0"), stack = 200},
	water = {name = "Water", value = 0.8, depth = 300.0, color = Color("6cc0f0"), stack = 200},
	plate = {name = "Iron plate", value = 2.5, depth = 160.0, color = Color("b8bfd6"), stack = 200},
	wire = {name = "Copper wire", value = 1.8, depth = 160.0, color = Color("e88e6e"), stack = 200},
	glass = {name = "Glass", value = 2.0, depth = 160.0, color = Color("c8f0ea"), stack = 200},
	refined = {name = "Refined manna", value = 11.0, depth = 1400.0, color = Color("ffd45a"), stack = 200},
	residue = {name = "Manna residue", value = 0.3, depth = 300.0, color = Color("8e6ca6"), stack = 200},
	fuel = {name = "Manna fuel", value = 3.0, depth = 200.0, color = Color("c8d848"), stack = 200},
	gear = {name = "Gearset", value = 8.0, depth = 140.0, color = Color("a6a9c8"), stack = 100},
	circuit = {name = "Circuit", value = 14.0, depth = 140.0, color = Color("5fc083"), stack = 100},
	steel = {name = "Fireforged steel", value = 11.0, depth = 140.0, color = Color("7c8db4"), stack = 100},
	canned = {name = "Pot of manna", value = 30.0, depth = 1100.0, color = Color("f7b26a"), stack = 100},
	feed = {name = "Serpent feed", value = 4.0, depth = 200.0, color = Color("a8c268"), stack = 200},
	motor = {name = "Motor", value = 46.0, depth = 80.0, color = Color("6f9ad2"), stack = 50},
	frame = {name = "Heavy frame", value = 88.0, depth = 70.0, color = Color("8b94bc"), stack = 50},
	bile = {name = "Serpent gall", value = 40.0, depth = 160.0, color = Color("5a86f0"), stack = 100},
	tooth = {name = "Serpent scale", value = 150.0, depth = 60.0, color = Color("fff2d8"), stack = 50},
	core = {name = "Logic core", value = 190.0, depth = 90.0, color = Color("b07ae6"), stack = 50},
	essence = {name = "Manna essence", value = 135.0, depth = 700.0, color = Color("ff7f6e"), stack = 50},
	elixir = {name = "Living water", value = 950.0, depth = 260.0, color = Color("5ad6ff"), stack = 20},
	brass = {name = "Brass fittings", value = 19.0, depth = 100.0, color = Color("d9a441"), stack = 100},       ## what a tier II is made with, and of these the next, see Tiers
	goldwork = {name = "Gold fittings", value = 110.0, depth = 60.0, color = Color("ffcf3f"), stack = 50},
	cunning = {name = "Cunning work", value = 570.0, depth = 50.0, color = Color("fff0b8"), stack = 20},
	blade_shard = {name = "Broken blade", value = 1.0, depth = 100.0, color = Color("d9dee8"), stack = 100},   # from here on what fallen enemies leave, see HELD.leaves
	shroud = {name = "Shroud", value = 2.0, depth = 100.0, color = Color("8f7fb8"), stack = 100},
	quill = {name = "Black quill", value = 2.0, depth = 100.0, color = Color("4a4666"), stack = 100},
	ember = {name = "Live ember", value = 3.0, depth = 100.0, color = Color("ff8a3c"), stack = 100},
	seal = {name = "Seal of wrath", value = 10.0, depth = 50.0, color = Color("c8304a"), stack = 50},
	fang = {name = "Serpent's tooth", value = 10.0, depth = 30.0, color = Color("efe6d0"), stack = 20},   # one from every grown serpent that is put to flight, for Rahab's Fang
	wheat = {name = "Wheat", value = 0.8, depth = 300.0, color = Color("f0c850"), stack = 200},
	grape = {name = "Grapes", value = 1.2, depth = 300.0, color = Color("8a5ac8"), stack = 200},
	honey = {name = "Honey", value = 7.0, depth = 150.0, color = Color("ffb020"), stack = 100},
	milk = {name = "Milk", value = 5.0, depth = 150.0, color = Color("fff8ea"), stack = 100},
	bread = {name = "Bread", value = 5.0, depth = 180.0, color = Color("d89a58"), stack = 100},
	wine = {name = "Wine", value = 12.0, depth = 180.0, color = Color("b03a68"), stack = 100},
	cake = {name = "Honey cake", value = 32.0, depth = 180.0, color = Color("f4b866"), stack = 100},
	sapphire = {name = "Sapphire", value = 30.0, depth = 80.0, color = Color("2f5fe0"), stack = 100, hard = 0.2},   # hard: how much of the usual ore a miner or a hand gets out of a vein of it
	onyx = {name = "Onyx", value = 42.0, depth = 60.0, color = Color("3a3350"), stack = 100, hard = 0.2},
	fish = {name = "Fish", value = 5.0, depth = 200.0, color = Color("8fb4d8"), stack = 100},
	deepfish = {name = "Fish of the deep", value = 45.0, depth = 60.0, color = Color("d8a53a"), stack = 100},
	greatfish = {name = "The great fish", value = 8000.0, depth = 4.0, color = Color("3f6f8f"), stack = 1},
}

## time in seconds for one craft at speed 1.
const RECIPES := {
	plate = {machine = "smelter", time = 2.0, input = {ore_fe = 2}, output = {plate = 1}},
	wire = {machine = "smelter", time = 2.0, input = {ore_cu = 1}, output = {wire = 1}},
	glass = {machine = "smelter", time = 3.0, input = {sand = 2}, output = {glass = 1}, tech = "glasswork"},
	steel = {machine = "smelter", time = 4.0, input = {plate = 2, residue = 1}, output = {steel = 1}, tech = "steelwork"},
	refined = {machine = "refinery", time = 2.0, input = {raw_spice = 3}, output = {refined = 1, residue = 1}},
	fuel = {machine = "refinery", time = 3.0, input = {residue = 2, water = 1}, output = {fuel = 1}, tech = "fuel"},
	feed = {machine = "refinery", time = 3.0, input = {residue = 2, water = 2}, output = {feed = 1}, tech = "worm_pens"},
	essence = {machine = "refinery", time = 6.0, input = {refined = 4, bile = 1, glass = 1}, output = {essence = 1}, tech = "essence"},
	elixir = {machine = "refinery", time = 15.0, input = {essence = 3, tooth = 1, core = 1}, output = {elixir = 1}, tech = "elixir"},
	gear = {machine = "assembler", time = 3.0, input = {plate = 2}, output = {gear = 1}},
	circuit = {machine = "assembler", time = 4.0, input = {wire = 3, glass = 1}, output = {circuit = 1}, tech = "electronics"},
	canned = {machine = "assembler", time = 3.0, input = {refined = 2, plate = 1}, output = {canned = 1}, tech = "canning"},
	motor = {machine = "assembler", time = 6.0, input = {gear = 2, wire = 4, steel = 1}, output = {motor = 1}, tech = "motors"},
	frame = {machine = "assembler", time = 10.0, input = {steel = 4, gear = 3}, output = {frame = 1}, tech = "frames"},
	core = {machine = "assembler", time = 12.0, input = {circuit = 5, refined = 3, motor = 1}, output = {core = 1}, tech = "logic"},
	brass = {machine = "assembler", time = 12, input = {steel = 1, wire = 3}, output = {brass = 1}, tech = "steelwork"},
	goldwork = {machine = "assembler", time = 60, input = {brass = 3, motor = 1}, output = {goldwork = 1}, tech = "frames"},
	cunning = {machine = "assembler", time = 180, input = {goldwork = 2, core = 1, essence = 1}, output = {cunning = 1}, tech = "logic"},
	bile = {machine = "worm_pen", time = 6.0, input = {feed = 2}, output = {bile = 1}, tech = "worm_pens"},
	tooth = {machine = "worm_pen", time = 24.0, input = {feed = 10, water = 4}, output = {tooth = 1}, tech = "worm_teeth"},
	# Writings: another way to what is made already, never a better one. `of`: the usual recipe. `writ`: its own name, under which it is kept in `techs`
	# once it is found. `field`: whose stronghold holds it, or whose rank asks for it at the scriptorium. keep: a captain's keep holds it. See the part `writings`.
	cast_gear = {machine = "smelter", time = 5.0, input = {steel = 1}, output = {gear = 2}, writ = "cast_gear", of = "gear", field = 1, name = "Cast gearsets"},
	iron_wire = {machine = "smelter", time = 3.0, input = {ore_fe = 2}, output = {wire = 1}, writ = "iron_wire", of = "wire", field = 2, name = "Iron wire"},
	ore_steel = {machine = "smelter", time = 6.0, input = {ore_fe = 5, fuel = 1}, output = {steel = 2}, writ = "ore_steel", of = "steel", field = 3, name = "Steel from the ore"},
	mind_motor = {machine = "assembler", time = 5.0, input = {circuit = 1, steel = 1, gear = 1}, output = {motor = 1}, writ = "mind_motor", of = "motor", field = 4, keep = true, name = "Motors with a mind"},
	veiled_circuit = {machine = "assembler", time = 5.0, input = {glass = 2, plate = 1}, output = {circuit = 1}, writ = "veiled_circuit", of = "circuit", field = 5, keep = true, name = "Veiled circuits"},
	hunt_feed = {machine = "refinery", time = 3.0, input = {canned = 1}, output = {feed = 12}, writ = "hunt_feed", of = "feed", field = 6, keep = true, name = "Feed of the hunt"},
	forged_frame = {machine = "smelter", time = 12.0, input = {steel = 6, fuel = 2}, output = {frame = 1}, writ = "forged_frame", of = "frame", field = 7, keep = true, name = "Forged frames"},
	fire_core = {machine = "assembler", time = 10.0, input = {circuit = 3, essence = 1}, output = {core = 1}, writ = "fire_core", of = "core", field = 7, keep = true, name = "Cores of fire"},
	# lost: nobody teaches it, it lies in the treasury of the scrolls. More ore than the usual way, for no steel, no wire and no hall.
	fine_brass = {machine = "smelter", time = 14.0, input = {ore_cu = 12, fuel = 2}, output = {brass = 1}, writ = "fine_brass", of = "brass", lost = true, name = "Fine copper"},   # Ezra 8:27
	wheat = {machine = "field", time = 30.0, input = {water = 2}, output = {wheat = 4}, tech = "fields"},
	grape = {machine = "vineyard", time = 30.0, input = {water = 3}, output = {grape = 4}, tech = "vines"},
	honey = {machine = "hive", time = 20.0, input = {}, output = {honey = 1}, tech = "vines"},
	fish = {machine = "seine", time = 12.0, input = {}, output = {fish = 1}, tech = "seines"},
	milk = {machine = "fold", time = 20.0, input = {wheat = 2, water = 2}, output = {milk = 2}, tech = "flocks"},
	bread = {machine = "bakehouse", time = 4.0, input = {wheat = 2, water = 1}, output = {bread = 1}, tech = "fields"},
	wine = {machine = "bakehouse", time = 8.0, input = {grape = 4}, output = {wine = 1}, tech = "vines"},
	cake = {machine = "bakehouse", time = 10.0, input = {bread = 1, honey = 1, milk = 1}, output = {cake = 1}, tech = "flocks"},
}
## What a writing costs where it is learned at the scriptorium, by its field: talents and goods, scaled to the crew as research is.
const WRITING_PRICES := [{}, {cost = 9000, items = {plate = 200}}, {cost = 20000, items = {gear = 100}}, {cost = 42000, items = {steel = 150}}, {cost = 64000, items = {circuit = 150}},
	{cost = 90000, items = {circuit = 300}}, {cost = 130000, items = {motor = 150}}, {cost = 180000, items = {motor = 250, circuit = 300}}]

## The hand press in the shack: slow and wasteful, but it gets a crew going again that has spent its last plates.
const PRESS := {plate = {ore_fe = 15}, wire = {ore_cu = 10}, gear = {plate = 15}}
const PRESS_MAKES := 5
const PRESS_TIME := 10.0
const HAND_RATE := 1.5            ## raw spice a second with the hand sifter
const HAND_ORE := 0.9
const BUYABLE := ["plate", "wire", "gear", "glass"]   ## the market sells these at BUY_MARKUP x value, so nobody can get stuck
const BUY_MARKUP := 4.0
const EYE_MOST := 5                     ## goods that one discerning eye tells apart
const PACK := 120                  ## items a person can carry
const BARE_CAP := 60.0             ## what you can keep before anything is built to hold it

## Item names <-> 1-based numbers used by the Rust core and the network.
static var KEYS: Array = [""] + ITEMS.keys()
static var IDX := _index()
static func _index() -> Dictionary:
	var r := {"": 0}; var i := 1
	for k in ITEMS: r[k] = i; i += 1
	return r

static func recipes_for(machine: String) -> Array:
	var r := []
	for k in RECIPES:
		if RECIPES[k].machine == machine: r.append(k)
	return r

static func fmt(n: float) -> String:
	var s := str(int(round(absf(n)))); var o := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0: o += ","
		o += s[i]
	return ("-" if n < 0 else "") + o
