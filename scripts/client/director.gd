class_name Director
extends Node
## Camera control for screenshots and the trailer. `--shot NAME --out FILE` renders one staged picture and quits.

## `--shot eyes` looks through the player's own eyes and takes one picture per row: name, weapon, action, seconds into it, look up or down, speed.
const EYES := [["stand", 0, 0, 1.0, -0.05, 0.0], ["down", 0, 0, 1.0, -1.25, 0.0], ["run", 0, 0, 1.3, -0.12, 8.0], ["sword", 1, 0, 1.0, -0.05, 0.0], ["sword_run", 1, 0, 1.2, -0.05, 8.0], ["cut0", 1, 4, 0.05, -0.05, 0.0], ["cut1", 1, 4, 0.09, -0.05, 0.0], ["cut2", 1, 4, 0.13, -0.05, 0.0], ["cut3", 1, 4, 0.20, -0.05, 0.0], ["heavy0", 1, 5, 0.25, -0.05, 0.0], ["heavy1", 1, 5, 0.33, -0.05, 0.0], ["heavy2", 1, 5, 0.37, -0.05, 0.0], ["heavy3", 1, 5, 0.45, -0.05, 0.0], ["guard", 1, 6, 0.6, -0.05, 0.0], ["lamp", 3, 0, 1.0, -0.15, 0.0], ["lamp_run", 3, 0, 1.2, -0.05, 8.0], ["place", 3, 17, 0.09, -0.15, 0.0], ["use", 0, 18, 0.18, -0.1, 0.0], ["pick0", 4, 8, 0.30, -0.35, 0.0], ["pick1", 4, 8, 0.43, -0.35, 0.0], ["stake0", 5, 15, 0.34, -0.5, 0.0], ["stake1", 5, 15, 0.62, -0.5, 0.0], ["dig", 2, 8, 0.9, -0.55, 0.0], ["dig2", 2, 8, 1.4, -0.55, 0.0], ["kneel", 0, 15, 0.8, -0.7, 0.0], ["tablets", 7, 0, 1.0, -0.15, 0.0], ["tablets_run", 7, 0, 1.2, -0.05, 8.0], ["slide", 0, 27, 0.7, -0.05, 9.0], ["slide_down", 0, 27, 0.7, -0.9, 9.0], ["slide_sword", 1, 27, 0.7, -0.05, 9.0], ["slide_lamp", 3, 27, 0.7, -0.15, 9.0], ["wall_l", 1, 28, 0.6, -0.05, 9.0], ["wall_r", 1, 29, 0.6, -0.05, 9.0], ["wall_lamp", 3, 29, 0.6, -0.05, 9.0], ["dash", 1, 7, 0.14, -0.05, 13.0], ["vault", 1, 30, 0.12, -0.15, 5.0], ["hang", 0, 31, 0.7, -0.15, 14.0], ["leap", 1, 13, 0.6, -0.05, 25.0]]
## `--shot desert` goes round the empty desert and takes one picture per row: name, clock, where, eye height, steps back from it, degrees turned, look up or down, lens, storm.
## Prints the graphics time of each. `--only feet,mesa` takes just those.
const DESERT := [["feet", 0.36, "deep", 1.7, 0.0, 200.0, -0.62, 60, 0.0], ["mid", 0.33, "deep", 1.7, 20.0, 200.0, -0.10, 60, 0.0], ["far", 0.40, "deep", 14.0, 60.0, 20.0, -0.06, 55, 0.0], ["noon", 0.47, "deep", 40.0, 120.0, 300.0, -0.16, 60, 0.0], ["spice", 0.34, "spice", 2.2, 74.0, 160.0, -0.10, 60, 0.0], ["spicefeet", 0.34, "spice", 1.7, 0.0, 160.0, -0.5, 60, 0.0], ["spicehigh", 0.42, "spice", 60.0, 150.0, 160.0, -0.38, 60, 0.0], ["mesa", 0.36, "mesa", 1.7, 34.0, 0.0, 0.08, 65, 0.0], ["foot", 0.36, "mesa", 1.7, 9.0, 0.0, -0.12, 65, 0.0], ["mesafar", 0.37, "mesa", 6.0, 210.0, 0.0, 0.02, 40, 0.0], ["ribs", 0.31, "ribs", 1.7, 11.0, 60.0, -0.05, 60, 0.0], ["pan", 0.35, "pan", 1.7, 16.0, 200.0, -0.16, 60, 0.0], ["crest", 0.31, "crest", 1.7, 26.0, 300.0, 0.06, 60, 0.25], ["evening", 0.725, "deep", 1.9, 40.0, 95.0, -0.03, 60, 0.0], ["storm", 0.45, "deep", 1.7, 20.0, 200.0, -0.04, 60, 0.75]]
## `--shot cab` sits in every vehicle and drives it with the real keys, one picture per row: name, clock, keys, seconds, degrees turned, look up or down, height. `--only thopter,airlifter/down` takes just those.
const CAB := [["day", 0.36, "W", 3.0, 0.0, -0.13, 32.0], ["turn", 0.34, "WA", 1.6, 24.0, -0.12, 32.0], ["left", 0.36, "", 0.8, 68.0, -0.22, 32.0], ["right", 0.36, "", 0.8, -62.0, -0.30, 32.0], ["down", 0.40, "", 0.8, 0.0, -0.95, 32.0], ["back", 0.40, "", 0.8, 170.0, -0.15, 32.0], ["night", 0.93, "W", 2.0, 0.0, -0.18, 32.0], ["dig", 0.70, "!", 2.5, 0.0, -0.20, 32.0], ["dock", 0.40, "", 1.0, 0.0, -1.10, 28.5]]
var w: World; var a := {}; var t := 0.0; var frames := 0; var cam: Camera3D
const SHOTS := {
	ice = [0.36, Vector3.ZERO, Vector3.ZERO, 55], follow = [0.36, Vector3.ZERO, Vector3.ZERO, 55], follow_far = [0.36, Vector3.ZERO, Vector3.ZERO, 55], vesper = [0.77, Vector3.ZERO, Vector3.ZERO, 55], baskets = [0.40, Vector3.ZERO, Vector3.ZERO, 55], wave = [0.36, Vector3.ZERO, Vector3.ZERO, 55], idle = [0.36, Vector3.ZERO, Vector3.ZERO, 55],
	frogs = [0.36, Vector3(8.8, 1.7, 42.4), Vector3(4.0, 0.3, 33.5), 55], locusts = [0.36, Vector3(-28, 2.4, 71), Vector3(-43, 3.4, 54), 60], darkness = [0.36, Vector3(-3, 1.75, 40), Vector3(-3, 1.3, 25), 65], blood = [0.36, Vector3.ZERO, Vector3.ZERO, 60], lampstand = [0.36, Vector3(-0.6, 1.5, 28.6), Vector3(-3, 1.0, 25), 45],
	dive = [0.36, Vector3.ZERO, Vector3.ZERO, 55],
	reach = [0.36, Vector3.ZERO, Vector3.ZERO, 55],
	flows = [0.36, Vector3.ZERO, Vector3.ZERO, 55], readout = [0.36, Vector3.ZERO, Vector3.ZERO, 55], swift = [0.36, Vector3(16, 12, 40), Vector3(24, 0, 8), 55], cords = [0.36, Vector3(16, 12, 40), Vector3(24, 0, 8), 55], chariots = [0.36, Vector3(16, 12, 40), Vector3(24, 0, 8), 55], hub = [0.36, Vector3(34, 13, 40), Vector3(-6, 5, -4), 60], factory = [0.33, Vector3(-62, 12, 2), Vector3(-34, 2, -34), 55], dressed = [0.33, Vector3(-62, 12, 2), Vector3(-34, 2, -34), 55], subdued = [0.33, Vector3(-62, 12, 2), Vector3(-34, 2, -34), 55], tablet = [0.33, Vector3(-60, 13, 10), Vector3(-41, 1, -21), 55], sand = [0.33, Vector3(60, 0, 235), Vector3(-40, 2, 300), 55], harvester = [0.68, Vector3(16, 0, 250), Vector3(-4, 3, 232), 42], figure = [0.70, Vector3(1.5, 0, 0), Vector3(0, 1.2, 0), 40],
	prints = [0.66, Vector3(30, 0, 240), Vector3(8, 0, 268), 60], worm = [0.70, Vector3(62, 0, 268), Vector3(0, 10, 235), 50], worm2 = [0.66, Vector3(14, 0, 186), Vector3(0, 13, 232), 58], dusk = [0.735, Vector3(90, 0, 60), Vector3(-10, 6, 0), 55], night = [0.93, Vector3(-50, 10, 30), Vector3(0, 6, -10), 60], leviathan = [0.33, Vector3.ZERO, Vector3.ZERO, 46], leviathan_side = [0.68, Vector3.ZERO, Vector3.ZERO, 50], leviathan_night = [0.80, Vector3.ZERO, Vector3.ZERO, 50], leviathan_up = [0.70, Vector3.ZERO, Vector3.ZERO, 52], leviathan_worm = [0.70, Vector3.ZERO, Vector3.ZERO, 55], behemoth = [0.33, Vector3.ZERO, Vector3.ZERO, 46], behemoth_side = [0.40, Vector3.ZERO, Vector3.ZERO, 50], behemoth_back = [0.36, Vector3.ZERO, Vector3.ZERO, 50], behemoth_up = [0.70, Vector3.ZERO, Vector3.ZERO, 52], thopter = [0.64, Vector3(20, 0, 16), Vector3(0, 0, 0), 50], fight = [0.70, Vector3(0, 0, 0), Vector3(0, 0, 0), 48], vista = [0.30, Vector3(250, 46, 330), Vector3(-200, -10, -200), 60]}

## Flying cranes at work. Clock, frames before the picture, camera, look at, person (all from the crawler), field of view.
const CRANE := {
	crane_in = [0.36, 100, Vector3(-56, 2.0, -54), Vector3(-2, 27, 0), Vector3(-48, 0, -46), 68], crane_hook = [0.36, 86, Vector3(-44, 2.2, -46), Vector3(2, 17, -2), Vector3(-39, 0, -38), 58], crane_fly = [0.72, 40, Vector3(-46, 2.0, -70), Vector3(0, 66, 0), Vector3(-42, 0, -60), 66],
	crane_land = [0.35, 40, Vector3(-46, 2.2, -50), Vector3(2, 22, 0), Vector3(-40, 0, -41), 62], crane_off = [0.35, 125, Vector3(-46, 2.2, -50), Vector3(2, 27, 0), Vector3(-40, 0, -41), 66], crane_small = [0.70, 40, Vector3(-15, 1.8, -17), Vector3(0, 9, 0), Vector3(-10.5, 0, -13.5), 74],
	lift_park = [0.34, 40, Vector3(-34, 2.0, -30), Vector3(0, 13, 0), Vector3(-23, 0, -17), 62], lift_hook = [0.36, 46, Vector3(-52, 5.0, -56), Vector3(0, 17, 0), Vector3(-40, 0, -40), 60], lift_carry = [0.70, 190, Vector3(-50, 2.0, -74), Vector3(0, 36, 0), Vector3(-42, 0, -62), 62]}
static func _crane(s: Sim, n: String, big := "leviathan") -> void:
	var small := n == "crane_small"; var yard := n in ["crane_land", "crane_off"]
	var at := s.air.yard(Data.GIANTS[big]) if yard else _flat(s); var e := s.spawn("harvester", at, "" if small else big); e.maxhp = 9e9; e.hp = 9e9; e.quiet = 1e9; e.yaw = 0.5; e.to = at; e.from = at; e.span = 26.0
	if yard: e.yaw = s.crawlers.across(at); e.from = at + (at - s.home()).normalized() * 200.0
	if n.begins_with("lift"):   # somebody flies it
		var c := s.spawn("airlifter", at); c.y = s.terrain.height(at.x, at.y); c.yaw = 0.5; c.state = "idle"
		if n == "lift_park": e.pos = at + Vector2(0, 400); c.yaw = 0.5; return
		c.driver = 99; c.hopper = e.id; c.cd = Data.AIRLIFTER.hook; if n == "lift_carry": c.cd = 0.0; c.y += 24.0
	match n:
		"crane_in": e.call = 8.0
		"crane_hook": e.call = 3.0
		"crane_fly": e.lift = 0.72; e.from = at + Vector2(30, 60); e.to = at - Vector2(200, 400); e.yaw = 0.46; e.pos = e.from
		"crane_land": e.lift = 0.12
		"crane_off": e.lift = 0.03
		"crane_small": e.lift = 0.84

static func prepare(o: Dictionary) -> void:
	var s := Net.sim; var n: String = o.shot; Stage.rich(s, 9, not n in ["shack", "home", "inside"] + STATION.keys() + FRUIT.keys())
	if n == "tiers": tiered = Stage.tiers(s)
	if n == "tent": s.fac.add("tent", _tent_spot(s), 1)
	if o.has("taken"): s.spice.nat.extracted = s.spice.reserve * float(o.taken); s.finished = float(o.taken) > 1.0; s.objective = Data.OBJECTIVES.size(); while s.level + 1 < Data.PROPHECIES.size() and Data.PROPHECIES[s.level + 1].pct <= float(o.taken): s.level += 1   # --hud --taken 1.12 shows the counter after the last rank, 1.0 --frames 120 the screen that marks it
	if n in ["shack", "home", "inside"]: Stage.home(s, 0 if n == "shack" else 5)
	if n in ["works", "stream"] or o.get("what", "") in ["works", "stroll"]: Stage.works(s); for k in s.storage: s.storage[k] = 9e5
	if n == "clear": Stage.base(s)
	if n in ["seasons", "hub", "tower", "factory", "tablet", "plan", "carve", "aloft", "dusk", "night", "vista", "bench", "frames", "ui", "dressed", "subdued", "plagues", "wonders", "parley", "prayer"] or o.get("what", "") in ["hub", "low", "dusk", "night", "graze"]: Stage.base(s)
	if n in ["dressed", "subdued"]: Stage.tended(s, n == "dressed")
	if n == "damage": Stage.base(s); _wreck(s)
	if n == "frames" and o.has("lay"): s.techs.merge(Data.TECHS); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 90000
	if n == "frames": Stage.city(s); s.serpents.spawn_worm(Data.erg_center(0)).state = "circle"; Probe.on = true
	if n == "frames": Stage.shrines(s, 24, Vector2i(0, 60))
	if n == "frames" and o.has("land"): Stage.tended(s, true); for id in Array(s.parts.land._streams()).slice(0, 512): s.parts.land._thorn(id)
	if n in ["harvester", "vista", "bench", "frames"]: Stage.harvesters(s, 5)
	if n == "frames" and o.has("flood"): Stage.flood(s, float(o.flood) if String(o.flood).is_valid_float() else 700.0, 2)
	if n in ["crane_land", "crane_off"] or n in FRUIT: Stage.home(s, 5)
	if n in ["frogs", "locusts", "darkness", "blood", "lampstand"]: Stage.plague(s, n if n != "lampstand" else "")
	if n in STATION: _stations(s, n)
	if n == "depths": Stage.base(s); Stage.crew(s, 4)
	if n == "callings": Stage.callings(s)
	if n in CRANE: _crane(s, n, o.get("giant", "leviathan"))
	if n == "drive": var e := s.spawn("harvester", _flat(s), o.get("giant", "leviathan")); e.maxhp = 9e9; e.hp = 9e9; e.quiet = 1e9; e.yaw = 0.5; e.auto = true; e.state = "go"; e.target = e.pos + Vector2(-sin(0.5), -cos(0.5)) * 400.0
	var big: String = n.get_slice("_", 0); if Data.GIANTS.has(big): var e := s.spawn("harvester", _flat(s), big); e.maxhp = 9e9; e.hp = 9e9; e.driver = 99; e.dig = not n.ends_with("_up"); e.quiet = 1e9; e.yaw = 0.5
	if n == "leviathan_worm": var e := s.serpents.spawn_worm(_flat(s), false, false, "old"); e.pos = _flat(s) + Vector2(38, 22); e.yaw = 0.9; e.state = "emerge"; e.dist = -1.0; e.t = 0.0
	if Data.GIANTS.has(big) and n.ends_with("_up"): for e in s.crawlers.giants(): e.lift = 0.72; e.span = 1e6; e.from = e.pos; e.to = e.pos + Vector2(0.1, 0.1)
	if n.begins_with("worm"): var e := s.serpents.spawn_worm(Data.erg_center(0)); e.pos = Data.erg_center(0); e.yaw = 0.15; e.state = "emerge"; e.dist = -1.0; e.t = 0.0
	if n == "ride": var e := s.serpents.spawn_worm(Vector2(-150, 560), false, false, "brood"); e.state = "circle"; e.t = 0.0; e.yaw = 0.4; s.gear["*"] = ["hooks"]
	if n == "beast": var at := _flat(s); var e := s.serpents.spawn_worm(at, false, false, String(o.get("sub", ""))); e.yaw = 0.9; e.pos = at + Vector2(sin(0.9), cos(0.9)) * 52.0; e.target = at; if not o.has("alone"): var h := s.spawn("harvester", at); h.maxhp = 600.0; h.hp = float(o.get("hp", "300")); h.yaw = 2.2
	if n in ["wreck", "tow"]:
		s.tick(1.05); var at: Vector2 = s.terrain.wrecks[0]; var h := s.spawn("harvester", at + at.normalized() * -14.5); h.maxhp = 600; h.hp = 600; h.yaw = atan2(at.x, at.y); h.state = "idle"
		for e: Sim.Ent in s.ents.values(): if n == "tow" and e.kind == "wreck" and e.home == 0: e.hopper = h.id; e.yaw = h.yaw
		if n == "wreck": s.ents.erase(h.id)
	if n == "cab":
		var c := _flat(s); s.techs.hooks = true; for k in ["", "behemoth", "leviathan"]: var e := s.spawn("harvester", c + Vector2(0, {behemoth = 110, leviathan = -110}.get(k, 0)), k); e.maxhp = 9e9; e.hp = 6.5e9; e.quiet = 1e9; e.yaw = 0.5; e.hopper = 0.58 * (Data.GIANTS[k].cap if k else 600.0)
		s.spawn("thopter", c + Vector2(40, 0)).yaw = 0.5; s.spawn("dove", c + Vector2(40, 30)).yaw = 0.5; s.spawn("eagle", c + Vector2(60, -30)).yaw = 0.5; var l := s.spawn("airlifter", c + Vector2(90, 60)); l.yaw = 0.5; l.state = "idle"
	if n == "drum": s.techs.thumpers = true
	if n in VILLAGE: s.ents.clear(); Stage.village(s, _flat(s), 0.7)
	if n == "frames" and o.has("deck"): var e := Stage.village(s, Vector2(-380, -60), 0.7, true); e.auto = true; e.state = "go"; e.target = Vector2(-300, 40)
	if n == "sold":
		var c := Vector2i((_flat(s) / Data.TILE).floor()); Stage.belt(s, "belt1", c, c + Vector2i(6, 0)); Stage.belt(s, "belt1", c + Vector2i(7, 0), c + Vector2i(7, 8))
		for x in [-6, 5]: Stage.belt(s, "belt1", c + Vector2i(x, -4), c + Vector2i(x + 4, -4)); Stage.put(s, "tunnel", c + Vector2i(-1 if x < 0 else 4, -4))   # a burrow
	if n in ["flows", "ui"]: Stage.flows(s, Vector2i((_flat(s) / Data.TILE).floor()))
	if n == "reach": Stage.base(s); Stage.farm(s, REACH_FARM); Stage.put(s, "potter", Vector2i(16, 24)); Stage.put(s, "crate", Vector2i(20, 25)); Stage.put(s, "repair", Vector2i(8, 9))
	if n == "dive": Stage.base(s); for i in 2: Stage.belt(s, "belt2", Vector2i(14 + i * 6, 40), Vector2i(14 + i * 6, 32))
	if n == "dive": Stage.put(s, "smelter", Vector2i(24, 35))
	if n == "readout": Stage.readout(s, Vector2i((_flat(s) / Data.TILE).floor()))
	if n == "rest": Stage.base(s)
	if n == "fishing": s.techs.merge(Data.TECHS); Stage.crew(s, 2)
	if n == "farm": s.techs.merge(Data.TECHS); Stage.crew(s, 3); Stage.farm(s, _meadow(s))
	if n == "dye": s.fac.add("windtrap", LILY, 0)
	if n == "baskets": for q in [["shack", Vector2i(-8, 34)], ["silo", Vector2i(-14, 36)]]: Stage.put(s, q[0], q[1])
	if n in CROWD: Stage.shrines(s, int(o.get("shrines", "3" if n == "vesper" else "24" if n == "follow_far" else "9")), Vector2i(0, 48))
	if n == "cords": Stage.cords(s)
	if n == "swift": Stage.cords(s); Stage.crew(s, 1)
	if n == "swift":
		var tile := Factory.tile(Vector3(41, 0, 92)); for i in 12: s.fac.add("window" if i % 3 == 1 else "panel", tile + Vector2i(6, -i), 0)
		Stage.put(s, "port", tile + Vector2i(-6, -3)); Stage.put(s, "crate", tile + Vector2i(-10, -3))
	if n in ["chariots", "ui"] or n == "frames" and o.has("chariots"): Stage.chariots(s)
	if n == "chariots" and "over" in String(o.get("only", "")): Stage.overhead(s, Vector2i(-16, 16))
	elif n == "chariots" and ("hang" in String(o.get("only", "")) or "under" in String(o.get("only", ""))): Stage.overhead(s, Vector2i(-16, 16), true)
	if o.has("fire"): s.gear["*"] = ["blade2", "blade3"]
	if n == "ui": s.spawn("harvester", Vector2(30, 300)); s.spawn("airlifter", Vector2(-20, 330))
	if n == "thopter": var e := s.spawn("thopter", Vector2(180, 80)); e.driver = 99
	if n in ["fight", "bench", "frames"]: for i in 9: var e := s.spawn("enemy", Vector2(70 + (i % 3) * 3.0, 40 + i * 1.6), ["raider", "duelist", "champion"][i % 3]); e.house = i % 4; e.maxhp = 99999; e.hp = 99999
	if n in FLOOD: Stage.base(s); Stage.home(s, 5)
	if n in TEMPLE: s.storm_t = 1e9; Stage.temple(s, int(o.get("stage", TEMPLE[n][1])), float(o.get("of", TEMPLE[n][2]))); Stage.crew(s, 4); if n == "temple_rising": Stage.shrines(s, 9, Factory.tile(s.terrain.at(Temple._from(s.parts.temple.site(), Vector2(28, 24)))), 5.0); s.construction.recount(); s.parts.temple.haul = true; for k in s.storage: s.storage[k] = 9e5
	s.parts.fruit.plant(); if n in FRUIT: s.parts.fruit.hang = ["discernment", "toil", 2]
	if n in MERCHANTS: s.level = maxi(s.level, Data.CARAVAN.level); s.parts.caravan._look()
	if n == "fruit_shame": s.parts.fruit.hang = []; s.parts.fruit.eaten = {discernment = 1}; s.parts.fruit.curses = {shame = 1104.0, sweat = 390.0}; s.mods_changed()
	var cam_shot: Array = TEMPLE[n].slice(0, 1) if n in TEMPLE else VILLAGE.get(n, SHOTS.get(n, SHOTS.hub)); s.clock = float(o.get("clock", CRANE[n][0] if n in CRANE else (STATION[n][0] if n in STATION else FRUIT.get(n, MERCHANTS.get(n, cam_shot[0])))))
	if n in FLOOD: s.clock = float(o.get("clock", "0.40")); Stage.crew(s, 4); Stage.flood(s, float(o.get("sec", FLOOD[n][0])), int(o.get("storeys", FLOOD[n][1])))
	s.parts.land.settle()   # as if all that had stood here for a long time
	if n.begins_with("keep_"): _keep_stage(s, n.trim_prefix("keep_"), int(o.get("flags", "1")))
	if n.begins_with("serpent"): _serpent_stage(s); if not o.has("clock"): s.clock = 0.40
	if o.has("herd"): for i in 8: s.parts.beasts.bring(Beasts.KINDS[i], Vector2(80, 0).rotated(i * TAU / 8.0), 4 if i % 2 else 3)

func start() -> void:
	if a.shot == "eyes": _eyes(); return
	if a.shot == "parley": _parley(); return
	if String(a.shot).begins_with("keep_"): _keep_shots(String(a.shot).trim_prefix("keep_")); return
	if String(a.shot).begins_with("serpent"): _serpent_shot(String(a.shot).trim_prefix("serpent").trim_prefix("_")); return
	if a.shot == "desert": _desert(); return
	if a.shot == "ice": _ice(); return
	if a.shot == "clear": _clear(); return
	if a.shot in ["grove", "river"]: _grove(); return
	if a.shot == "levels": _levels(); return
	if a.shot == "glide": _glide(); return
	if a.shot == "seasons": _seasons(); return
	if a.shot == "farm": _farm(); return
	if a.shot == "fishing": _fishing(); return
	if a.shot == "bow": _bow(); return
	if a.shot == "depths": _depths(); return
	if a.shot == "friends": _ringside(); return
	if a.shot == "banner": _standard(); return
	if a.shot == "servants": _clay(); return
	if a.shot in ["camp", "spoils"]: _camp(); return
	if a.shot in FORTS: _forts(); return
	if a.shot == "blink": _blink(); return
	if a.shot == "people": _people(); return
	if a.shot == "horns": _horns(); return
	if a.shot in FRUIT: _fruit(); return
	if a.shot in MERCHANTS: _merchants(); return
	if a.shot in ["chronicle", "leaf"]: _chronicle(); return
	if a.shot == "dream": _dream(); return
	if a.shot == "damage": _damage(); return
	if a.shot == "lens": _camera_shot(); return
	if a.shot == "works": _works(); return
	if a.shot == "tiers": _tiers(); return
	if a.shot == "sold": _sold(); return
	if a.shot == "flows": _flows(); return
	if a.shot == "readout": _readout(); return
	if a.shot == "reach": _reach(); return
	if a.shot == "dive": _dive(); return
	if a.shot == "tower": _tower(); return
	if a.shot == "smite": _smite(); return
	if a.shot == "caverns": _caverns(); return
	if a.shot == "clouds": _clouds_shot(); return
	if String(a.shot).begins_with("along"): _along(); return
	if a.shot in BIRDS: _birds(); return
	if a.shot in VILLAGE: _village(); return
	if a.shot == "bells": _bells(); return
	if a.shot in FEAST: _feast(); return
	if a.shot in FLOOD: _flood(); return
	if a.shot in TEMPLE: _temple(); return
	if a.shot in SCROLL_SHOTS: _scrolls(); return
	if a.shot in ["belly", "bulge"]: _jonah(); return
	if a.shot == "linen": _linen(); return
	if a.shot == "stream": _stream(); return
	if a.shot == "cords": _cords(); return
	if a.shot == "swift": _swift(); return
	if a.shot == "ui": _ui(); return
	if a.shot == "console": _console(); return
	if a.shot == "chariots": _chariots(); return
	if a.shot in CROWD: _crowd(); return
	if a.shot == "carve": _carving(); return
	if a.shot == "aloft": _aloft(); return
	if a.shot == "plagues": _plagues(); return
	if a.shot == "wonders": _wonders(); return
	if a.shot == "prayer": _prayer(); return
	if a.shot == "visions": _visions(); return
	if a.shot == "step": var q: Array = FileAccess.open(a.state, FileAccess.READ).get_var(); w.player.pos = q[1]; w.player.yaw = q[2]; w.player.body_yaw = q[2]; w.player.control = false; if a.has("open"): w.hud.open(a.open)
	if a.shot == "step": return
	if a.shot == "mirror" and a.has("saint"): Settings.profile.look = Look.to_text(Look.saint(int(a.saint))); w.ents.dress(w.my_id)
	if a.shot == "mirror" and a.has("clock"): Net.sim.clock = float(a.clock); w.st.clock = Net.sim.clock; w.sky.clock = Net.sim.clock
	if a.shot == "mirror": var pl := w.player; pl.pos = w.terrain.at(Vector2(12, 178)); pl.body_yaw = float(a.get("yaw", "2.4")); pl.control = false; w.hud.open("likeness"); w.hud.cur.glass.go(int(a.get("tab", "0"))); pl.view.glass_blend = 1.0; return
	if a.shot == "beast": _beast(); return
	if a.shot == "chains": _chains(); return
	if a.shot in ["beasts", "beasts_night", "naming"]: _beasts(); return
	if a.shot == "dye": _dye(); return
	if a.shot == "duel": _duel(); return
	if a.shot in ["ride", "drum", "drive"]: _play(); return
	if a.shot == "cab": _cabs(); return
	cam = w.player.cam; w.player.camera_owned = false; w.player.control = false; w.hud.visible = o_hud(); var p := w.player
	match a.shot:
		"shack": p.pos = w.terrain.at(Vector2(1.5, 7.5)); p.body_yaw = 0.3
		"tent": var at: Vector2 = w.fac.of("tent")[0].center(); p.pos = w.terrain.at(at + Vector2(-2.6, 2.4)); p.body_yaw = -2.4
		"home": p.pos = w.terrain.at(Vector2(3, 15)); p.body_yaw = -0.5
		"inside": p.pos = w.terrain.at(Vector2(9, 5)); p.pos.y = w.fac.deck(Vector3(9, p.pos.y + 1.0, 5)); p.body_yaw = 2.2
		"callings": p.pos = w.terrain.at(Vector2(3, 15)); p.body_yaw = -0.5; w.hud.visible = true; w.hud.open("callings")
		"figure": p.pos = w.terrain.at(Vector2(0, 160)); p.body_yaw = 0.6; p.weapon = 1; p.anim = 1 << 5
		"tablet": p.pos = w.terrain.at(Vector2(-44, -16)); p.body_yaw = -0.6; _tablet().hang(1); if a.has("mirror"): w.feature("tablets").command("mirror")
		"plan": _half_built()
		"wreck", "tow": var at: Vector2 = w.terrain.wrecks[0]; var side := at.normalized().rotated(PI * 0.5); p.pos = w.terrain.at(at + side * 7.0); p.body_yaw = atan2(side.x, side.y)
		"fight": p.pos = w.terrain.at(Vector2(68, 48)); p.body_yaw = -1.6; p.weapon = 1; p.pose = int(a.get("act", str(Figures.BLOCK))) | 32; p.anim = p.pose
		"sand", "worm", "worm2": p.pos = w.terrain.at(Vector2(10, 262)); p.weapon = 1
		"frogs", "locusts", "darkness", "blood": w.feature("plagues").view.settle(); var at: Array = String(a.get("stand", {locusts = "-34,63,0.9", darkness = "-1.6,31,2.9", blood = "0,9,0"}.get(a.shot, "5.4,37.5,0.4"))).split_floats(","); p.pos = w.terrain.at(Vector2(at[0], at[1])); p.body_yaw = at[2]   # --stand x,z,yaw
	if a.shot in STATION: for b: Factory.B in w.fac.machines: if b.kind == "station": b.data.life = 1.0   # somebody has been at work for a while
	if a.shot in STATION and STATION[a.shot].size() > 6: w.hud.open(STATION[a.shot][6])
	if a.shot in STATION: p.pos = _at_station(STATION[a.shot][4]); var at: Vector2 = w.fac.station(STATION[a.shot][1], Vector2.ZERO).center() - p.p2(); p.body_yaw = atan2(-at.x, -at.y); p.yaw = p.body_yaw
	if a.has("open"): var k := int(a.get("tab", "0")); w.hud.pages.build.cat = k; w.hud.pages.market.tab = k; w.hud.pages.settings.tab = k; w.hud.open(a.open)
	if a.shot.begins_with("worm"): w.effect("emerge", w.terrain.at(Data.erg_center(0)), 0)
	place()
## `--shot tent`: where the tent in the field stands, on the rock of the first outpost towards its rim.
static func _tent_spot(s: Sim) -> Vector2i:
	var c := s.terrain.outposts[1]
	for i in 900:
		var tile := Factory.tile(s.terrain.at(c + Vector2.from_angle(i * 2.4) * (26.0 - i * 0.03))); if s.fac.can_place("tent", tile) == "": return tile
	return Factory.tile(s.terrain.at(c))
func _plans() -> void:
	var part = Net.sim.parts.plans; if part.list: return
	for name_ in ["W".repeat(Data.TABLET.letters), "Forge"]:
		var rows := []; var x := 0
		for k: String in Data.BUILDINGS: if not k in Data.TABLET_NOT and Pattern.layer(k) < 0 and x + int(Data.BUILDINGS[k].size) <= 32: rows.append([k, x, 0, 0, "", ""]); x += int(Data.BUILDINGS[k].size)
		var q: Dictionary = part._add({name = name_, by = "Sabri of the long river", at = Vector2i(0, 80), size = Vector2i(32, 8), rows = rows, left = PackedInt32Array(range(rows.size())), had = 1024}); q.hold = true; Net.sim.emit.call("plan", part._full(q), 0)
## `--shot plan`: a house of five by five with forges beside it, laid as a plan and half built. A stream lies where one of its own goes.
func _half_built() -> void:
	var p := w.player; var part = Net.sim.parts.plans; var s := Net.sim; s.techs.merge(Data.TECHS); w.st.techs = s.techs.keys()
	@warning_ignore("integer_division")
	var rows := Stage.hall(5).filter(func(r): return r[0] != "rack"); for i in 3: rows.append(["smelter", 6, i * 3 - (i / 3), 0, "plate", ""])
	for x in 9: rows.append(["belt1", x, 8, 0, "", ""])
	rows = Pattern.order(rows); var at := Vector2i.ZERO; var states := PackedByteArray()
	for i in 200:
		at = Vector2i(-24, -14) + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 3.0); Pattern.check(s.fac, s.techs, rows, at, states, 0, rows.size()); if states.count(Pattern.FREE) == rows.size(): break
	var stone := s.fac.add("belt1", at + Vector2i(6, 8), 1); w.placed([stone.id, stone.type, stone.pos, stone.rot, stone.hp, "", ""], false)
	var q: Dictionary = part._add({name = "Forge house", by = "Tahn", at = at, size = Vector2i(9, 9), rows = rows, left = PackedInt32Array(range(rows.size())), had = rows.size()}); s.emit.call("plan", part._full(q), 0)
	for k in Data.ITEMS: s.storage[k] = 9000
	for i in 57: var k: Array = part.next(Vector2.ZERO, INF); if k: part.put(k[0], k[1])
	for k in Data.ITEMS: s.storage[k] = 0
	for i in q.left: if rows[i][0] == "belt1" and rows[i][1] == 6: q.wait[i] = INF   # where the stray stream lies there is no room: that one is red
	part._tell()
	var mid := Vector2(at + Vector2i(4, 5)) * Data.TILE; p.pos = w.terrain.at(mid + Vector2(10, 9)); p.body_yaw = atan2(10.0, 9.0); var look := w.terrain.at(mid + Vector2(2, 1)) + Vector3.UP; var eye := look + Vector3(7, 11, 17)
	if not a.has("eye"): a.eye = "%f,%f,%f,%f,%f,%f" % [eye.x, eye.y, eye.z, look.x, look.y, look.z]
	print("SHOT plan at %s, %d of %d stand" % [at, q.had - q.left.size(), q.had])
## `--shot aloft`: the free camera over the base. `--with belt1` draws a line of that, `--with remove` points at a machine to take down, `--with tablet` hangs one.
func _aloft() -> void:
	var p := w.player; var what := String(a.get("with", "")); p.pos = w.terrain.at(Vector2(38, 48)); p.yaw = 0.3; w.hud.visible = true; if what == "tablet": _tablet().hang(1)
	else: p.deeds.command("overview")
	if what == "remove": p.deeds.command("remove")
	elif Data.BUILDINGS.has(what): p.builder.set_build(what)
	await _blind(14); for q in [Vector2(27, 45), Vector2(47, 45)] if Data.BUILDINGS.has(what) else [Vector2(41, 41) if what == "tablet" else Vector2(31, 33)]:
		_point(w.terrain.at(q)); await _blind(4)
		if Data.BUILDINGS.has(what) and p.builder.drag.x == 9999: p.deeds.press()
	for i in 6: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a.out); print("SHOT aloft ", p.builder.cursor); get_tree().quit()
## Frames that nobody looks at are not drawn.
func _blind(n: int) -> void:
	RenderingServer.render_loop_enabled = false; for i in n: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
## The pointer goes where that place is in the picture.
func _point(at: Vector3) -> void: get_viewport().warp_mouse(w.player.cam.unproject_position(at))
## `--shot carve`: from above, a frame half drawn over the row of smelters. With `--down 1` they are to be taken down, with `--move 1` three of them hang at the pointer,
## with `--rest 1` three were switched off by a friend, with 2 the window of one is open, too.
func _carving() -> void:
	var down: bool = a.has("down"); var moved: bool = a.has("move"); var f := w.feature("moving" if moved else "clear" if down else "tablets"); var p := w.player; p.pos = w.terrain.at(Vector2(38, 48)); p.yaw = 0.0
	if down or moved or a.has("rest"): p.sky.show(true)
	if down: p.deeds.command("remove")
	elif moved: f.take()
	elif not a.has("rest"): f._carve()
	w.hud.visible = true; await _blind(14)
	if a.has("rest"):
		var l := range(3).map(func(i): return Net.sim.fac.at(Vector2i(8 + i * 4, 15)).id); Net.sim.request(1, "rest", [l, true]); for i in l: w.fac.rested[i] = "Tahn"
		w.feature("switches")._key = []; if a.rest != "1": w.hud.open_machine(w.fac.all[l[2]])
		await _blind(10)
	else:
		for q in [Vector2(15, 23), Vector2(41, 41) if moved else Vector2(67, 41)]:
			_point(w.terrain.at(q)); await _blind(4)
			if not f._frame.drawn: f.press()
		if moved: f.release(); _point(w.terrain.at(Vector2(30, 52))); await _blind(12)
	for i in 6: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a.out); print("SHOT carve ", w.feature("moving")._red if moved else f._frame.words.text if not a.has("rest") else ""); get_tree().quit()
## Three tablets in the list, with their pictures made at once, as staged pages are not stepped, one of them in the hands of a friend who is there for the host, too, or the next word from it takes the name away. The first of them the row of smelters `Stage.base` builds.
func _tablet() -> Feature:
	var f := w.feature("tablets"); var i := 0; f.heads = []; var friend := Sim.P.new(); friend.peer = 2; friend.name = "Tahn"; friend.pos = w.terrain.at(Vector2(0, 60)); Net.sim.players[2] = friend
	for q in [["Smelters in a row", "Ilyra", Rect2i(8, 12, 25, 8), true, 0], ["Three crafters", "Tahn", Rect2i(12, 4, 15, 4), false, 0], ["Refinery with its ports and a canning line", "Ilyra", Rect2i(-27, -27, 16, 23), true, 2]]:
		i += 1; var slab := Pattern.take(Net.sim.fac, q[2]); slab.name = q[0]; f.Plan.picture(slab); f.bodies[i] = slab; f.heads.append([i, q[0], q[1], slab.size.x, slab.size.y, slab.rows.size(), q[3], q[4], q[1] != "Tahn"])
	return f
## The page of your shelf with two folders and long names, or with nothing on it. The player's own is not looked at: the list is made up in memory.
func _shelf_staged(none: bool) -> void:
	var f := _tablet(); var rect := [Rect2i(8, 12, 25, 8), Rect2i(12, 4, 15, 4), Rect2i(-27, -27, 16, 23)]; _shelf_was = Shelf.dir; Shelf.dir = "user://no_shelf/"; f.shelf = Shelf.new(); f.shelf.begun = true; f.shelf._seen = [].hash(); f._tab = 1; f._folder = ""
	if none: return
	for q in [["A line of ovens", "Iron works", 0], ["Gear mill", "Iron works", 1], ["Refinery with its ports and more", "", 2], ["Smelters in a row", "Iron works", 0], ["Three crafters", "", 1], ["W".repeat(Data.TABLET.letters), "Far fields and vineyards", 2], ["Canning line", "Far fields and vineyards", 1], ["Forge", "", 0]]:
		var slab := Pattern.take(Net.sim.fac, rect[q[2]]); slab.name = q[0]; f.Plan.picture(slab); f.shelf._list.append({name = q[0], folder = q[1], tablet = slab, file = "user://no_shelf/%s.txt" % q[0], at = [0, 0]})
	f.shelf._list.sort_custom(Shelf._before)
var _shelf_was := ""
## The window of the chariots: 0 a chariot with many orders and a fault, 1 one that gets its first, 2 a stop, 3 before there is any, 4 a stop when there can be
## no more of them, 5 a full one with nowhere to unload, 6 choosing whose orders to copy and 7 sharing them, both with as many of long names as there can be. Its id.
func _staged(how: int) -> int:
	var c: Part = Net.sim.parts.chariots; var f := w.feature("chariots"); var ids: Array = c.stops.keys(); var q: Dictionary = c.list[2]; c.stops[ids[0]].name = "Abel-beth-maachah II"
	q.name = "Kibroth-hattaavah II"; q.orders = [] if how == 1 else range(6).map(func(i): return [ids[i % 2], i % 3, 45]); q.at = 1 if how != 1 else 0; q.say = "Bitten, 58 s left"; f.state(c.state() if how != 3 else {}); f.at = ids[0] if how in [2, 4] else q.id; f._adding = how == 1
	if how >= 4: f._asked = 1 << 40   # what the host says of them would put it right again
	if how == 4: for i in Data.CHARIOT.max - f.list.size(): f.list[-9 - i] = {name = Data.CHARIOT_NAMES[-1 - i], load = {}, orders = [], at = 0, with = 0, say = ""}
	if how >= 6: for i in Data.CHARIOT.max - f.list.size(): f.list[-9 - i] = {name = "Kibroth-hattaavah %d" % (i + 3), load = {}, orders = q.orders.duplicate(true), at = 0, with = 0, say = ""}
	if how == 7: for k: int in [q.id, -9, -10, -11]: f.list[k].with = 1
	f._copying = how == 6; f._reveal = f._copying
	if how == 5: f.list[q.id].merge({say = "", load = {plate = Data.CHARIOT.cart * Data.CHARIOT.carts}}, true); for k: int in f.stops: f.stops[k][1] = 0
	return q.id
func _mouse(at: Vector2, b: MouseButton) -> void:
	for e: InputEventMouse in [InputEventMouseMotion.new(), InputEventMouseButton.new()]:
		e.position = at; e.global_position = at; if e is InputEventMouseButton: e.button_index = b; e.pressed = true
		get_viewport().push_input(e, true)
## `--shot console`: its log with a row of every kind, what completes a line, the log read back, and the smallest it can be over an open window. `--only log,list` takes just those.
func _console() -> void:
	done = true; var p := w.player; cam = p.cam; p.pos = w.terrain.at(Vector2(3, 15)); p.yaw = 0.2; p.pitch = -0.05; for i in 20: await RenderingServer.frame_post_draw
	w.hud.visible = false; for i in 2: await RenderingServer.frame_post_draw
	var sheet := CanvasLayer.new(); add_child(sheet); var pic := TextureRect.new(); pic.set_anchors_preset(Control.PRESET_FULL_RECT); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image()); sheet.add_child(pic); get_viewport().disable_3d = true; w.hud.visible = true   # as in `_ui`: one picture of the world behind all of them
	for q in ["log", "list", "wheel", "marked", "read", "small"]:
		if a.has("only") and not q in String(a.only).split(","): continue
		Con.wipe(); Con.past = []; Con.place = Rect2(); Con.open(); var v = Con.view; var e: LineEdit = v.entry
		Con.run("developer 1"); Con.say("Loaded 214 sounds", "dev"); Con.run("developer"); Con.run("developer 0"); Con.run("fovv 80"); Con.run("alias home \"echo home; wait 2; echo there\"; home")
		Con.say("Can't use cheat command god in multiplayer, unless the server has sv_cheats set to 1.", "warn"); Con.say("Cannot call method 'height' on a null value.   scripts/client/features/chariots.gd:223", "bad"); Con.say("Saved First Expedition", "good"); Con.run("cvarlist con_fi")
		Con.say("The harvester at the second field stands still, its hopper is full and no seraph has room for it. ".repeat(2).strip_edges())
		if q == "list": e.text = "con_"; v._ask(); for i in 3: v._step(1)
		if q == "wheel": v._line("c"); v._ask(); v._step(1); v._step(1); await RenderingServer.frame_post_draw; for i in 2: _mouse(v._btns[4].get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
		if q == "wheel": v._pick = v._top + 7; v._line(v._rows[v._pick][0]); v._put_list()   # the keys at one row, the mouse at another
		if q == "marked":
			for i in 3: await RenderingServer.frame_post_draw
			var r: Rect2 = v.text.get_global_rect(); _mouse(r.position + Vector2(60, 30), MOUSE_BUTTON_LEFT); get_viewport().warp_mouse(r.position + Vector2(300, 210))   # what is marked follows the real pointer
		if q == "read": Con.run("cmdlist"); v._line("find manna")
		if q == "small": Con.close(); w.hud.open("stores"); Con.place = Rect2(40, 60, 100, 100); Con.open(); v._line("c"); v._ask()
		for i in 12: await RenderingServer.frame_post_draw
		if q == "read": v._roll(-1.0); v.grip._light(true); for i in 6: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q); print("SHOT console ", q); v.grip._light(false); Con.close(); if w.hud.win: w.hud.close()
	get_tree().quit()
## `--shot ice`: winter on still water, with somebody standing on it. From near, from far with running water behind, half crept in from the banks,
## and the same place in summer. `--only near,far` takes just those, `--eye x,y,z,lx,ly,lz` another place from whoever stands there.
func _ice() -> void:
	done = true; cam = w.player.cam; var p := w.player; p.camera_owned = false; p.control = false; w.hud.visible = o_hud(); var ter := w.terrain; var out := String(a.out).trim_suffix(".png")
	var q := _pond(ter); var at: Vector2 = q[0]; var way: Vector2 = q[1]; var side := way.orthogonal(); var own := String(a.get("eye", "")).split_floats(",")
	p.pos = ter.bed_at(at); p.pos.y = maxf(p.pos.y, ter.level); p.body_yaw = atan2(way.x, way.y) + 0.5; p.yaw = p.body_yaw
	for n: String in ["near", "far", "half", "summer"]:
		if a.has("only") and not n in String(a.only).split(","): continue
		Net.sim.days = Data.SEASONS.days * (1 if n == "summer" else 3); for i in 10: await get_tree().process_frame
		w.feature("seasons").hello(Net.sim.parts.seasons.state()); if n == "half": w.garden.ice(0.45)
		var back := 6.0 if n == "near" else 26.0; var e := Vector2(at.x, at.y) - way * back + side * back * 0.3; var eye := Vector3(e.x, maxf(ter.height(e.x, e.y), ter.level) + (2.6 if n == "near" else 24.0), e.y)
		var to := Vector3(at.x, ter.level + 0.8, at.y) if n == "near" else Vector3(at.x + way.x * 20.0, ter.level, at.y + way.y * 20.0)
		if own.size() == 6: eye = p.pos + Vector3(own[0], own[1], own[2]); to = p.pos + Vector3(own[3], own[4], own[5])
		cam.fov = float(a.get("fov", "55")); cam.look_at_from_position(eye, to); for i in 30: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT ice ", n, " at ", at)
	get_tree().quit()
## A wide still pond near home with running water not far off: [the middle of it, the way to the running water].
func _pond(ter: Terrain) -> Array:
	var best := [Vector2(0, 100), Vector2(0, 1)]; var most := -1e9
	for i in 2500:
		var p := Vector2.from_angle(i * 2.39996) * (60.0 + i * 0.28); if not ter.still(p) or ter.bed_height(p.x, p.y) > ter.level - 0.6: continue
		@warning_ignore("integer_division")
		var v := -p.length() * 0.01; for k in 24: var o: Vector2 = p + Vector2.from_angle(k * TAU / 8.0) * (5.0 + (k / 8) * 6.0); v += float(ter.still(o)) - 2.0 * float(ter.is_rock(o.x, o.y))
		var way := Vector2.ZERO; var most_run := 0
		for k in 16:
			var d := Vector2.from_angle(k * TAU / 16.0); var run := 0
			for j in 8: var o: Vector2 = p + d * (16.0 + j * 4.0); run += int(ter.wet(o.x, o.y) and not ter.still(o)) - 4 * int(ter.is_rock(o.x, o.y))
			if run > most_run: most_run = run; way = d
		v += most_run * 3.0
		if v > most: most = v; best = [p, way if way != Vector2.ZERO else Vector2(0, 1)]
	return best

## `--shot follow` and the like: the pilgrims behind somebody who kneels, from 3 m and from 60 m, at dusk round their shrines, on the way to a store, and the wave of a
## movement through all of them in eight moments. `follow_deck`: they wait below a giant, whoever they follow is on its deck. `follow_dark`: they stand still in the thick darkness, and that one goes on. `--act kneel|dead|float|run|sneak` another movement, `--eye x,y,z,lx,ly,lz` another place, from whoever they follow and as that one looks.
const CROWD := ["follow", "follow_far", "follow_deck", "follow_dark", "vesper", "baskets", "wave", "idle"]
func _crowd() -> void:
	cam = w.player.cam; var p := w.player; p.camera_owned = false; p.control = false; w.hud.visible = o_hud(); var s := Net.sim; var f := w.feature("multitude"); var m: Part = s.parts.multitude; var out := String(a.out).trim_suffix(".png"); var c: NativeCrowd = f.crowd
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + n + ".png"); print("SHOT %s%s, %d of them, %d draws, gpu %.1f ms" % [a.shot, n, c.count(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true); m._gather(); var o: Vector2 = m.shrines[0]; for q in m.shrines: if q.distance_to(Vector2(0, 96)) < o.distance_to(Vector2(0, 96)): o = q
	p.pos = w.terrain.at(o + Vector2(7, 9)); p.yaw = -0.6; p.body_yaw = p.yaw; var own := String(a.get("eye", "")).split_floats(",")
	var look := func(eye: Vector3, to: Vector3, fov: float) -> void:
		if own.size() == 6: eye = Vector3(own[0], own[1], own[2]); to = Vector3(own[3], own[4], own[5])
		var x := Transform3D(Basis(Vector3.UP, p.body_yaw), p.pos); var e := x * eye; e.y = maxf(e.y, w.terrain.height(e.x, e.z) + 0.4); cam.fov = float(a.get("fov", str(fov))); cam.look_at_from_position(e, x * to)
	var hold := func(eye: Vector3, to: Vector3, fov: float, n: int) -> void:   # every frame: `Between` moves the camera, too
		for i in n: look.call(eye, to, fov); await get_tree().process_frame
	if a.shot in ["vesper", "idle"]:
		p.pos = w.terrain.at(o + Vector2(14, 16)); p.body_yaw = atan2(p.pos.x - o.x, p.pos.z - o.y); RenderingServer.render_loop_enabled = false; for i in 900: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true; look.call(Vector3(0, 2.0, 0), Vector3(0, 0.6, -14), 55.0); for i in 14: await get_tree().process_frame
		if a.has("census"): print("SHOT %d in full, %d plain, %d shadows" % range(3).map(c.used)); await _census(); return
		await snap.call(""); var q := Vector3(o.x, w.terrain.height(o.x, o.y), o.y); var best := 0.0   # the group that sings, or the shrine, from between two of them
		for e in c.choirs(): if e.w > best: best = e.w; q = Vector3(e.x, e.y, e.z)
		var from := Vector3(p.pos.x - q.x, 0, p.pos.z - q.z).normalized().rotated(Vector3.UP, 0.9); cam.fov = 60.0; cam.look_at_from_position(q + from * 8.5 + Vector3.UP * 2.9, q - from * 1.5 + Vector3.UP * 0.9); for i in 14: await get_tree().process_frame
		await snap.call("_near"); var who := range(c.count()).filter(func(k): return c.act_of(k) == 0); who.sort_custom(func(i, j): return c.place(i).distance_to(p.pos) < c.place(j).distance_to(p.pos))
		if a.shot == "idle" and who: for i in 14:   # one of them, from as near as you would stand
			var b := c.stand(who[0]).basis.z; var face := Vector3(-b.x, 0, -b.z).rotated(Vector3.UP, 0.5); var at := c.place(who[0]); cam.fov = 45.0; cam.look_at_from_position(at + face * 2.6 + Vector3.UP * 1.55, at + Vector3.UP * 0.95); await get_tree().process_frame
		if a.shot == "idle" and who: await snap.call("_one")
		get_tree().quit(); return
	m.love = {s.players[w.my_id].name: 100.0}; m._choose(); RenderingServer.render_loop_enabled = false
	for i in 420: var k := i / 420.0; p.yaw += get_process_delta_time() * 0.16 * (1.0 if k < 0.6 else -0.4); p.body_yaw = p.yaw; _go(p, Data.PACE.walk * (0.8 if a.shot != "baskets" else 0.0)); await get_tree().process_frame
	p.ground_speed = 0.0; p.vel = Vector3.ZERO; print("SHOT follows %d with %d behind" % [m.lead, m.followers()]); var act := String(a.get("act", "kneel")); var pose: int = {kneel = Figures.KNEEL, dead = Figures.DEAD, float = Figures.FLOAT, sneak = Figures.SNEAK, smite = Figures.SMITE, idle = 0}.get(act, 0)
	if a.shot == "baskets":
		s.players[w.my_id].pack = {plate = 400}; for i in 700: await get_tree().process_frame; if range(50).filter(func(k): return c.act_of(k) == 11 and c.place(k).distance_to(p.pos) > 9.0).size() >= 14: break
		for i in 110: await get_tree().process_frame   # until they are out in the open
		RenderingServer.render_loop_enabled = true; for i in 14: await get_tree().process_frame
		var mid := Vector3.ZERO; var n := 0; for k in 50: var q := c.place(k); if c.act_of(k) == 11: mid += q; n += 1
		if n: mid /= n; var side := (mid - p.pos).cross(Vector3.UP).normalized(); for i in 10: cam.fov = 50.0; cam.look_at_from_position(w.terrain.at(Vector2(mid.x + side.x * 5.5, mid.z + side.z * 5.5)) + Vector3.UP * 1.9, mid + Vector3.UP * 0.7); await get_tree().process_frame
		await snap.call(""); get_tree().quit(); return
	if a.shot == "follow_deck":
		var stair := Vector3(2.6, 0, 40.0); var e := Stage.village(s, p.p2() - Vector2(stair.x, stair.z).rotated(-p.yaw), p.yaw); for i in 60: await get_tree().process_frame
		var h: Node3D = w.ents.view[e.id].node; s.seats.hold(s.players[w.my_id], e.id, Sim.WALKS); w.feature("village").put(e.id, Vector3(2.4, Deck.Y, 13.6)); p.body_yaw = p.yaw + PI; for i in 240: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true; print("SHOT up %s, follows %d with %d, they %s" % [Village.up(s.players[w.my_id]), m.lead, m.followers(), range(50).map(c.act_of)]); for q in [["", Vector3(17.0, 6.0, 58.0), Vector3(1.0, 8.0, 26.0), 60.0], ["_over", Vector3(0.0, 29.0, 8.0), Vector3(1.4, 6.0, 34.0), 55.0]]:
			for i in 16: cam.fov = q[3]; cam.look_at_from_position(h.transform * (q[1] as Vector3), h.transform * (q[2] as Vector3)); await get_tree().process_frame
			await snap.call(q[0])
		get_tree().quit(); return
	if a.shot == "follow_dark":
		var from := p.pos; s.parts.plagues.begin("darkness"); for i in 420: _go(p, Data.PACE.walk if i < 150 else 0.0); await get_tree().process_frame
		p.ground_speed = 0.0; RenderingServer.render_loop_enabled = true; print("SHOT dark %s, follows %d with %d, %.1f m on, they %s" % [m.dark, m.lead, m.followers(), from.distance_to(p.pos), range(50).map(c.act_of)]); var x := Transform3D(Basis(Vector3.UP, p.yaw), from)
		for i in 16: cam.fov = 60.0; cam.look_at_from_position(x * Vector3(-2.6, 1.9, -1.4), x * Vector3(0.4, 0.8, 3.0)); await get_tree().process_frame
		await snap.call(""); get_tree().quit(); return
	if a.shot == "wave":
		var eye := Vector3(-9.0, 4.5, 3.0); var to := Vector3(0.5, 0.4, 5.5); RenderingServer.render_loop_enabled = true; await hold.call(eye, to, 55.0, 8)
		p.pose = pose; for i in 8:
			await snap.call("_%d" % i); for k in 9: RenderingServer.render_loop_enabled = k > 5; await hold.call(eye, to, 55.0, 1)
		get_tree().quit(); return
	p.pose = pose; for i in 110: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	if a.shot == "follow_far": await hold.call(Vector3(-38.0, 14.0, -44.0), Vector3(0, 0.5, 6), 32.0, 16)
	else: await hold.call(Vector3(-1.1, 1.75, -2.8), Vector3(0.4, 0.7, 3.0), 60.0, 16)
	await snap.call(""); if a.shot == "follow": await hold.call(Vector3(4.5, 1.5, 7.0), Vector3(0.0, 0.6, 5.0), 55.0, 14)
	if a.shot == "follow": await snap.call("_side")
	get_tree().quit()
## `--shot chariots`: the golden track and what runs on it, a row of pictures: `--only far,bend`. `--eye x,y,z,lx,ly,lz` takes one, in metres
## from the first corner of the track. `--curse shame` lies on everybody.
const FIRE := {
	far = [Vector3(-9, 13, 40), Vector3(22, 0, 10), 55], low = [Vector3(38, 2.2, 10), Vector3(20, 1, 10), 60], bend = [Vector3(3.4, 2.6, 5.4), Vector3(1.4, 0, 1.2), 50], switch = [Vector3(21.5, 3.4, 5.6), Vector3(17, 0, 1), 46], cross = [Vector3(29, 3.6, 27.5), Vector3(33, 0, 23), 48], end = [Vector3(30.2, 1.7, -10), Vector3(33, 0.3, -7), 50], slope = [Vector3(49, 2.4, 3), Vector3(46.5, 0, 15), 55], stop = [Vector3(56, 4.5, 12), Vector3(40, 2, -4), 50], lamp = [Vector3(28.0, 1.9, 27.4), Vector3(25, 1.0, 23.4), 45]}
## The same seen from a car: which chariot, which car, eye and look in its own frame, field of view.
const BESIDE := {
	side = [1, 0, Vector3(7.5, 1.9, -1.5), Vector3(0, 1.2, -1.2), 50], front = [1, 0, Vector3(3.2, 1.5, -8.5), Vector3(0, 1.3, -2), 50], steed = [1, 0, Vector3(3.6, 1.7, -4.4), Vector3(0.2, 1.3, -3), 45], back = [2, 4, Vector3(3.5, 3.6, 7.5), Vector3(0, 1, -6), 60], rider = [0, 0, Vector3(3.4, 2.4, 2.8), Vector3(0, 1.4, -0.6), 50], bench = [0, 1, Vector3(-3.0, 2.0, -2.0), Vector3(0, 1.2, 0), 45], embers = [2, 0, Vector3(5.5, 1.8, -5.0), Vector3(0, 1.2, -1.4), 50], cart = [2, 2, Vector3(4.5, 2.4, 2.5), Vector3(0, 0.8, 0), 45], turn = [0, 1, Vector3(13, 4.5, -2), Vector3(0, 1, -2), 50],
	over = [-1, 0, Vector3(17, -2.5, 8), Vector3(0, -2.2, 1), 55], hang = [-1, 1, Vector3(15, -1.5, -9), Vector3(0, -2.4, -1), 60], under = [-1, 0, Vector3(4.5, -4.4, -7), Vector3(0, -1.0, 1), 70]}   # turn: head and tail change places, in eight moments. over: whoever is in the air, only when it is asked for
func _turning(s: Sim, f, id: int) -> void:
	var q: Array = BESIDE.turn; var x: Transform3D = f._car(id, q[1]); s.fac.rails.turn(id); RenderingServer.render_loop_enabled = false; for i in 200: await get_tree().process_frame; if f._turned: break
	RenderingServer.render_loop_enabled = true; var n := 0; for i in 34:
		cam.fov = q[4]; cam.look_at_from_position(x * q[2], x * q[3]); await get_tree().process_frame; if not i in [0, 2, 4, 6, 10, 16, 24, 33]: continue
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_turn%d.png" % n); n += 1
	print("SHOT chariots turn ", n)
## Through your own eyes, on the way: at the reins, on a bench, and at the reins while head and tail change places.
func _aboard(s: Sim, f, id: int, n: String) -> void:
	var p := w.player; var k: int = 1 if n == "seat" else f.REINS; for q: Sim.P in s.seats.held_by(id): if q.seat == k or n == "seat" and q.seat < f.REINS: s.seats.let_go(q); w.ents.over[q.peer] = []   # any arm on that picture would be your own
	s.seats.hold(s.players[w.my_id], id, k); p.on = id; p.seat = k; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pitch = -0.42; p.yaw = f.seat(id, k).basis.get_euler().y + (0.5 if k == 1 else 0.0); var draw := func(yes: bool) -> void: RenderingServer.render_loop_enabled = yes
	draw.call(false); var saw := 0; s.fac.rails.pull(id, 1.0 if n != "about" else 0.0, 0); for i in 40: await get_tree().process_frame
	if n == "about": s.fac.rails.turn(id); for i in 200: await get_tree().process_frame; if f._turned: break
	draw.call(true); for i in 16:
		await get_tree().process_frame; if n != "about" and i < 8 or n == "about" and i % 2 and w.between.n < 2: continue
		await RenderingServer.frame_post_draw; print("SHOT chariots %s %d drawn %s eye %s" % [n, i, w.between.fresh, cam.global_position]); if n != "about" and i < 14: continue
		get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s%d.png" % [n, saw]); saw += 1
	p.camera_owned = false
func _chariots() -> void:
	cam = w.player.cam; w.player.camera_owned = false; w.player.control = false; w.hud.visible = o_hud(); var s := Net.sim; var c: Part = s.parts.chariots; var f := w.feature("chariots"); var p := w.player; var o := Vector2(Stage.LOOP) * 2.0; p.pos = w.terrain.at(o + Vector2(20, 5))
	var g := func(v: Vector3) -> Vector3: var at := o + Vector2(v.x, v.z); return Vector3(at.x, w.terrain.height(at.x, at.y) + v.y, at.y)
	for i in 2: var q := s.join(2 + i, ["Benjamin", "Ruth"][i]); q.guise = Look.any(5 + i); w.looks[2 + i] = q.guise; s.seats.hold(q, c.list[0].id, [8, 0][i]); q.anim = [Figures.RIDE, Figures.SIT][i]
	if c.list.size() > 3: for i in 2: s.seats.hold(s.players[2 + i], c.list[i - 2].id, i); s.players[2 + i].anim = Figures.SIT
	if a.has("curse"): s.parts.fruit.curses[a.curse] = 600.0; s.mods_changed()
	if a.has("open"): f.at = c.list[1].id if not a.has("tab") else c.stops.keys()[0]; w.hud.open("chariots")
	RenderingServer.render_loop_enabled = false; for i in 90: await get_tree().process_frame   # nobody looks yet
	RenderingServer.render_loop_enabled = true; var own := String(a.get("eye", "")).split_floats(","); var names: Array = ["eye"] if own.size() == 6 else FIRE.keys() + BESIDE.keys() + ["reins", "seat", "about"]; var up := 0
	for n: String in names:
		if n not in String(a.get("only", n if n not in ["over", "hang", "under"] else "")).split(","): continue
		if n == "rider" or n == "bench": s.parts.chariots.request(s.players[2], "chariot_pull", [c.list[0].id, 1.0, 0])
		if n == "turn": await _turning(s, f, c.list[0].id); continue
		if n in ["reins", "seat", "about"]: await _aboard(s, f, c.list[0].id, n); continue
		var many := int(a.get("frames", "14")); if n in ["over", "hang"] or n == "under" and up == 0: up = await _over(c, f, n != "over"); many = 4
		for i in many:
			RenderingServer.render_loop_enabled = i >= many - 4   # what is drawn before nobody looks at
			if own.size() == 6: cam.fov = 50; cam.look_at_from_position(g.call(Vector3(own[0], own[1], own[2])), g.call(Vector3(own[3], own[4], own[5])))
			elif FIRE.has(n): cam.fov = FIRE[n][2]; cam.look_at_from_position(g.call(FIRE[n][0]), g.call(FIRE[n][1]))
			else: var q: Array = BESIDE[n]; var x: Transform3D = f._car(c.list[q[0]].id if q[0] >= 0 else up, q[1]); cam.fov = q[4]; cam.look_at_from_position(x * q[2], x * q[3])
			await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % n); print("SHOT chariots ", n, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()
## Waits until one of the last two passes over the other, or has been hanging for a while (`still`). Which one.
func _over(c: Part, f: Feature, still: bool) -> int:
	var two: Array = c.list.slice(-2).map(func(q): return q.id); var r := Net.sim.fac.rails; w.player.pos = w.terrain.at(Vector2(f._car(two[0], 0).origin.x, f._car(two[0], 0).origin.z + 24)); RenderingServer.render_loop_enabled = false; var saw := 0
	for i in 1800:
		await get_tree().process_frame; for k in 2: if r.height(two[k], 0) > 5.4:
			var x: Transform3D = f._car(two[k], 0); var far: float = Vector2(x.origin.x - f._car(two[1 - k], 0).origin.x, x.origin.z - f._car(two[1 - k], 0).origin.z).length(); if far < 2.0 and not still or saw > 20: return two[k]
			RenderingServer.render_loop_enabled = still or far < 12.0; saw += int(still); cam.fov = BESIDE.over[4]; cam.look_at_from_position(x * BESIDE.over[2], x * BESIDE.over[3])   # the whirl only turns while somebody looks
	return two[0]
## Stations, seen from the front of one: [clock, which, eye, what it looks at, where somebody stands, field of view]. In metres from its middle, the front is -z.
const STATION := {
	st_yard = [0.36, "study", Vector3(16, 9.0, -30), Vector3(-6, 1.0, 4), Vector3(0.4, 0, -3.0), 62], st_yard_night = [0.93, "study", Vector3(16, 9.0, -30), Vector3(-6, 1.0, 4), Vector3(0.4, 0, -3.0), 62],
	st_study = [0.36, "study", Vector3(4.6, 2.2, -5.6), Vector3(0, 1.2, 0), Vector3(-1.0, 0, -2.7), 48], st_study_near = [0.66, "study", Vector3(0.9, 1.7, -3.4), Vector3(-0.1, 1.15, 0), Vector3(9, 0, -9), 62], st_study_night = [0.93, "study", Vector3(3.2, 1.9, -5.0), Vector3(0, 1.2, 0), Vector3(-1.0, 0, -2.7), 52],
	st_workshop = [0.36, "workshop", Vector3(-4.4, 2.2, -5.6), Vector3(0, 1.3, 0), Vector3(0.9, 0, -2.6), 48], st_workshop_near = [0.66, "workshop", Vector3(-0.6, 1.7, -3.5), Vector3(0.1, 1.35, 0), Vector3(9, 0, -9), 62], st_workshop_night = [0.93, "workshop", Vector3(-3.2, 1.9, -5.0), Vector3(0, 1.3, 0), Vector3(0.9, 0, -2.6), 52],
	st_garage = [0.36, "garage", Vector3(-14, 2.6, -21), Vector3(0, 3.6, -2), Vector3(6.6, 0, -7.6), 52], st_garage_near = [0.66, "garage", Vector3(6.6, 1.7, -9.0), Vector3(3.0, 2.6, -4), Vector3(5.4, 0, -7.2), 66], st_garage_night = [0.93, "garage", Vector3(-13, 2.4, -19), Vector3(0, 3.6, -2), Vector3(6.6, 0, -7.6), 54],
	st_airfield = [0.36, "airfield", Vector3(17, 5.0, -14), Vector3(-1, 2.6, 0), Vector3(3.4, 0, -7.4), 56], st_airfield_near = [0.66, "airfield", Vector3(6.4, 1.8, -7.6), Vector3(-1.5, 1.6, 1.0), Vector3(4.2, 0, -5.4), 66], st_airfield_night = [0.93, "airfield", Vector3(-15, 5.0, -19), Vector3(0, 2.4, 0), Vector3(3.4, 0, -7.4), 56],
	nest = [0.36, "nest", Vector3(9.5, 4.2, -12.5), Vector3(0.4, 1.9, 0.4), Vector3(3.2, 0, -6.6), 56], st_nest_near = [0.66, "nest", Vector3(5.6, 1.8, -7.4), Vector3(-0.6, 1.4, 0), Vector3(3.6, 0, -5.8), 66], st_win_nest = [0.36, "nest", Vector3(13, 5.0, -18), Vector3(-1, 2.0, 0), Vector3(3.4, 0, -6.6), 56, "nest"],
	st_win_research = [0.36, "study", Vector3(4.6, 2.2, -5.6), Vector3(0, 1.2, 0), Vector3(-1.0, 0, -2.7), 48, "research"], st_win_away = [0.36, "study", Vector3(4.6, 2.2, -45), Vector3(0, 1.2, -20), Vector3(1, 0, -40), 48, "research"], st_goal = [0.36, "study", Vector3(4.6, 2.2, -45), Vector3(0, 1.2, -20), Vector3(1, 0, -40), 48],
	law = [0.36, "law", Vector3(1.9, 1.75, -4.3), Vector3(0.1, 1.05, 0), Vector3(-1.25, 0, -2.2), 52], law_near = [0.40, "law", Vector3(0.5, 1.6, -1.9), Vector3(0.35, 1.25, 0), Vector3(-3.4, 0, -2.0), 62], law_night = [0.93, "law", Vector3(1.9, 1.75, -4.3), Vector3(0.1, 1.05, 0), Vector3(-1.25, 0, -2.2), 52], law_win = [0.36, "law", Vector3(1.9, 1.75, -4.3), Vector3(0.1, 1.05, 0), Vector3(-1.25, 0, -2.2), 52, "law"],
	st_win_offer = [0.36, "study", Vector3(4.6, 2.2, -5.6), Vector3(0, 1.2, 0), Vector3(-1.0, 0, -2.7), 48, "research"], st_offer = [0.36, "study", Vector3(4.6, 2.2, -12), Vector3(0, 1.2, 0), Vector3(3, 0, -8), 56],   # a rank that asks for two goods, part of one given
	st_win_garage = [0.36, "garage", Vector3(15, 3.0, -24), Vector3(0, 3.6, -2), Vector3(5.4, 0, -7.6), 52, "garage"], st_win_airfield = [0.36, "airfield", Vector3(15, 6.0, -20), Vector3(-1, 2.6, 0), Vector3(3.4, 0, -7.4), 56, "airfield"],
	st_win_workshop = [0.36, "workshop", Vector3(-4.4, 2.2, -5.6), Vector3(0, 1.3, 0), Vector3(0.9, 0, -2.6), 48, "workshop"], st_win_stores = [0.36, "shack", Vector3(6, 2.4, -8), Vector3(0, 1.2, 0), Vector3(-1.0, 0, -5.0), 48, "stores"],
	st_harbour = [0.36, "harbour", Vector3(-15, 5.5, -15), Vector3(0, 1.6, -3), Vector3(1.2, 0, -2.0), 56], st_harbour_night = [0.93, "harbour", Vector3(-15, 5.5, -15), Vector3(0, 1.6, -3), Vector3(1.2, 0, -2.0), 56], st_harbour_near = [0.66, "harbour", Vector3(3.4, 2.4, 3.6), Vector3(-0.6, 1.5, -4.0), Vector3(-0.6, 0, -2.2), 66],
}
static func _stations(s: Sim, n: String) -> void:
	Stage.stations(s); var q: Array = STATION[n]; if q[1] == "law": Stage.laws(s)
	if "_win_" in n or n == "st_goal": for tech in Data.TECHS: if Data.TECHS[tech].level >= (2 if q[-1] is String and q[-1] == "research" else 6) and tech != "thopter" or tech == "fuel": s.techs.erase(tech)
	if "_win_" in n or n == "st_goal": s.gear = {"*": ["blade2"]}; s.goals = [["tech", "carryall", "Ada"], ["build", "refinery", "Ada"], ["buy", "harvester", "Tahn"]]; s.storage.steel = 24
	if n.ends_with("_offer"):
		s.level = 6; s.storage.brass = 90; s.storage.motor = 25; var o: Offering = s.parts.offering; o.given(); o._given = {brass = 60}; s.objective = Data.OBJECTIVES.size()
		for k in Data.TECHS: if Data.TECHS[k].level <= 6: s.techs[k] = true
		if n == "st_offer": s.spice.nat.extracted = s.spice.reserve * Data.PROPHECIES[7].pct * 1.02; s.goals = []
	if q[1] == "garage": var b := s.fac.station("garage", Vector2.ZERO); var f := Vector2(Factory.DIRS[b.rot]); var e := s.spawn("harvester", b.center() + f * (6.0 if n != "st_garage_near" else 1.0)); e.maxhp = 600; e.hp = 600; e.yaw = atan2(-f.x, -f.y); e.state = "out"; e.to = b.center() + f * 26.0; e.cd = 1e9
	if q[1] == "harbour": Ships.set_process(false); Stage.harbour(s);
	if q[1] == "nest": var b := s.fac.station("nest", Vector2.ZERO); var e := s.spawn("dove", b.center()); e.maxhp = 120; e.hp = 120; e.yaw = 0.7; e.state = "idle"; e.y = s.fac.floor_at(e.pos, 0.0); var c := s.spawn("eagle", b.center() + Vector2(11, 5)); c.maxhp = 260; c.hp = 260; c.yaw = -0.5; c.state = "idle"; c.y = s.terrain.height(c.pos.x, c.pos.y)
	if q[1] == "airfield": var b := s.fac.station("airfield", Vector2.ZERO); var e := s.spawn("thopter", b.center()); e.maxhp = 200; e.hp = 200; e.yaw = 0.6; e.state = "idle"; var c := s.spawn("airlifter", b.center() + Vector2(0, 60)); c.state = "away"; c.t = 0.0
func _at_station(q: Vector3) -> Vector3: var b: Factory.B = w.fac.station(STATION[a.shot][1], Vector2.ZERO); var x: Transform3D = b.data.xf; var r := x * Vector3(q.x, 0, q.z); r.y = maxf(w.terrain.height(r.x, r.z), x.origin.y if Vector2(q.x, q.z).length() < b.size else -1e9) + q.y; return r
func o_hud() -> bool: return a.has("hud")
var _crane_at := Transform3D.IDENTITY
func place() -> void:
	var s: Array = SHOTS.get(a.shot, SHOTS.hub); var e: Vector3 = s[1]; var l: Vector3 = s[2]; if String(a.get("eye", "")).count(",") == 5: var u := String(a.eye).split_floats(","); e = Vector3(u[0], u[1], u[2]); l = Vector3(u[3], u[4], u[5])   # --eye camera, look at
	var g := func(v: Vector3) -> Vector3: return Vector3(v.x, w.terrain.height(v.x, v.z) + maxf(v.y, 0.0), v.z)
	if a.shot in STATION: var q: Array = STATION[a.shot]; cam.fov = q[5]; cam.look_at_from_position(_at_station(q[2]), _at_station(q[3])); return
	if a.shot in CRANE:
		var q: Array = CRANE[a.shot].duplicate(); if a.has("eye"): var v: PackedFloat64Array = String(a.eye).split_floats(","); q[2] = Vector3(v[0], v[1], v[2]); q[3] = Vector3(v[3], v[4], v[5])   # --eye camera, look at
		for x in w.ents.view.values(): if x.kind == ("airlifter" if a.shot == "lift_park" else "harvester") and _crane_at == Transform3D.IDENTITY: _crane_at = Transform3D(Basis(Vector3.UP, x.yaw + (PI if a.has("flip") else 0.0)), w.terrain.at(x.pos))
		e = _crane_at * q[2]; l = _crane_at * q[3]; e.y = w.terrain.height(e.x, e.z) + q[2].y; var m: Vector3 = _crane_at * q[4]; w.player.pos = w.terrain.at(Vector2(m.x, m.z)); w.player.body_yaw = _crane_at.basis.get_euler().y + 2.4; cam.fov = q[5]; cam.look_at_from_position(e, l); return
	match a.shot:
		"figure": var p := w.player.pos; e = p + Vector3(-1.3, 1.5, -2.5); l = p + Vector3(0, 1.05, 0); if a.has("eye"): var q: PackedFloat64Array = String(a.eye).split_floats(","); e = p + Vector3(q[0], q[1], q[2]); if q.size() > 5: l = p + Vector3(q[3], q[4], q[5])
		"wreck", "tow": var at: Vector2 = w.terrain.wrecks[0]; var side := at.normalized().rotated(PI * 0.5); e = g.call(Vector3(at.x + side.x * 19.0 + at.normalized().x * 9.0, 2.4, at.y + side.y * 19.0 + at.normalized().y * 9.0)); l = w.terrain.at(at - at.normalized() * (0.0 if a.shot == "wreck" else 4.0)) + Vector3.UP * 3.5
		"fight": var p := w.player.pos; e = p + Vector3(-3.2, 2.1, 4.4); l = p + Vector3(3.5, 1.0, -3.5)
		"leviathan", "leviathan_side", "leviathan_night", "leviathan_up", "leviathan_worm", "behemoth", "behemoth_side", "behemoth_back", "behemoth_up": for x in w.ents.view.values(): if Data.GIANTS.has(x.sub): var o: Transform3D = Transform3D(Basis(Vector3.UP, x.yaw), x.node.position); var q: Array = {leviathan = [Vector3(27, 3, -42), Vector3(1, 7, -6)], leviathan_side = [Vector3(38, 2.2, 14), Vector3(0, 8, 1)], leviathan_night = [Vector3(-30, 3, -40), Vector3(0, 7, -4)], leviathan_up = [Vector3(-74, 8, -62), Vector3(0, 12, 0)], leviathan_worm = [Vector3(-52, 4, -44), Vector3(8, 14, 0)], behemoth = [Vector3(31, 4, -46), Vector3(1, 5, -7)], behemoth_side = [Vector3(46, 9, -4), Vector3(0, 5, 0)], behemoth_back = [Vector3(-40, 13, 44), Vector3(0, 5, 0)], behemoth_up = [Vector3(-74, 8, -62), Vector3(0, 12, 0)]}[a.shot]; e = o * q[0]; l = o * q[1]; e.y = w.terrain.height(e.x, e.z) + maxf(q[0].y, 2.0); var m: Vector3 = o * (Vector3(15, 0, -27) if not a.shot.ends_with("_side") else Vector3(18, 0, -3)); if a.shot.begins_with("behemoth"): m = o * (Vector3(21, 0, -26) if a.shot == "behemoth" else Vector3(-20, 0, 14) if a.shot == "behemoth_back" else Vector3(20, 0, -4)); w.player.pos = w.terrain.at(Vector2(m.x, m.z)); w.player.body_yaw = x.yaw + 1.2
		"shack": e = g.call(Vector3(-8.0, 1.7, 13.0)); l = g.call(Vector3(0, 1.6, 0))
		"tent": var at: Vector2 = w.fac.of("tent")[0].center(); var u := String(a.get("eye", "4.2,2.3,7.4")).split_floats(","); e = g.call(Vector3(at.x + u[0], u[1], at.y + u[2])); l = g.call(Vector3(at.x, 0.9, at.y))
		"home": e = g.call(Vector3(-5.0, 3.6, 25.0)); l = g.call(Vector3(6, 2.2, 2))
		"inside": var p := w.player.pos; e = p + Vector3(2.2, 1.7, 0.2); l = p + Vector3(-2.2, 1.2, -4.5)
		"thopter": for x in w.ents.view.values(): if x.kind == "thopter": l = x.node.position; var q := String(a.get("eye", "-9,2.2,-11")).split_floats(","); e = l + Vector3(q[0], q[1], q[2]); e.y = maxf(e.y, w.terrain.height(e.x, e.z) + 0.6)
		"harvester": for x in w.ents.view.values(): if x.kind == "harvester": l = x.node.position + Vector3(0, 3, 0); e = l + Vector3(13, 0.5, -15); e.y = w.terrain.height(e.x, e.z) + 2.2; break
		"prints": e = g.call(Vector3(e.x, 9.0, e.z)); l = g.call(l)
		"sand", "worm", "worm2": e = g.call(Vector3(e.x, 2.0, e.z)); l = g.call(l)
		"dusk": e = g.call(Vector3(e.x, 2.4, e.z))
		"frogs", "locusts", "darkness", "lampstand": e = g.call(e); l = g.call(l)
		"blood":   # --eye metres from the bank, up, round it, how high to look
			var q: Array = w.feature("plagues").seen.springs[0]; var c := Vector3(q[0], w.terrain.level, q[1]); var o := c.normalized() * -1.0; o.y = 0.0; var i := 0; while i < 60 and w.terrain.wet(c.x + o.x * i, c.z + o.z * i): i += 1
			var u := String(a.get("eye", "9,6,0.5,0")).split_floats(","); e = c + (o * (i + u[0])).rotated(Vector3.UP, u[2]); e.y = maxf(w.terrain.height(e.x, e.z), c.y) + u[1]; l = c + Vector3.UP * u[3]; w.player.pos = w.terrain.at(Vector2(c.x + o.x * (i + 1.2), c.z + o.z * (i + 1.2))); w.player.body_yaw = atan2(o.x, o.z)
		_: e.y += 5.0; l.y += 5.0
	cam.fov = s[3]; cam.look_at_from_position(e, l)
## `--shot ride`, `drum` and `drive`: the real controls and the real camera. `--at 1,3.5` says at which seconds pictures are taken.
func _play() -> void:
	var p := w.player; w.hud.visible = o_hud(); if not a.has("set-cab"): Settings.v.cab = false
	await get_tree().process_frame; await get_tree().process_frame
	while a.shot == "ride" and not w.ents.view.values().any(func(x): return x.kind == "worm"): p.pos = w.terrain.at(Vector2(-150, 560)); await get_tree().process_frame
	if a.shot == "ride":
		var e: Dictionary = w.ents.view.values().filter(func(x): return x.kind == "worm")[0]; for i in 12: p.pos = w.terrain.at(e.pos); p.yaw = e.yaw; await get_tree().process_frame
		p.riding.ride(e.id); Net.send("mount", [e.id])
	if a.shot == "drum": var d := w.terrain.deeps[0]; p.pos = w.terrain.at(d + Vector2(3, 0)); p.yaw = 0.9; p.pitch = -0.45; p.set_physics_process(true)
	if a.shot == "drum": while not p.grounded: await get_tree().process_frame
	if a.shot == "drum": p.tools.plant()
	if a.shot == "drive":   # --giant behemoth, --flip x from behind
		p.control = false; w.player.camera_owned = false; while not w.ents.view.values().any(func(x): return Data.GIANTS.has(x.sub)): await get_tree().process_frame
		var e: Dictionary = w.ents.view.values().filter(func(x): return Data.GIANTS.has(x.sub))[0]; var b := Basis(Vector3.UP, e.yaw); var from: Vector3 = w.terrain.at(e.pos); var k := 1.0 if a.has("flip") else -1.0
		var me := from + b * Vector3(24, 0, 20.0 * k - 8.0); p.pos = w.terrain.at(Vector2(me.x, me.z)); var o := Camera3D.new(); add_child(o); o.fov = 50; var c := from + b * Vector3(32, 0, 34.0 * k); c.y = w.terrain.height(c.x, c.z) + (9.0 if a.has("flip") else 3.0); o.look_at_from_position(c, from + b * Vector3(8, 2, 6.0 * k - 8.0)); o.make_current()
	var t0 := t; var n := 0
	for at in String(a.get("at", "1,3.5")).split_floats(","):
		while t - t0 < at:
			await get_tree().process_frame
			if a.shot == "ride": p.yaw += sin(t * 0.8) * 0.5 * get_process_delta_time(); p.pitch = 0.02
			elif t - t0 > 1.2: p.pitch = move_toward(p.pitch, 0.06, 0.02); for b in Net.sim.fac.machines: if b.kind == "thumper" and b.data.get("call", 0) >= 0 and t - t0 > 1.5: b.data.call = Data.DRUM_CALL
		if a.has("far"):   # from beside, to see how it all fits together
			var o := Camera3D.new(); add_child(o); o.fov = 50; o.look_at_from_position(p.pos + p.fwd().rotated(Vector3.UP, 1.4) * float(a.far) + Vector3.UP * 4.0, p.pos); o.make_current(); await get_tree().process_frame
		if DisplayServer.get_name() == "headless": continue
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%d.png" % n); n += 1
	get_tree().quit()
## `--shot chains`: a party holds a harvester, from outside, from its wheel, on the map and in the market. `--sub behemoth`: a giant.
func _chains() -> void:
	var p := w.player; var s := Net.sim; var wr: Wrath = s.parts.wrath; cam = p.cam; s.fac.add("mast", Vector2i(60, 60), 0); var c := _flat(s); var sub := String(a.get("sub", "")); var big := 5.0 if sub else 1.0; var h := s.spawn("harvester", c, sub); h.maxhp = 1e9; h.hp = 5e8; h.yaw = 0.6; h.hopper = 240.0; h.driver = w.my_id; h.quiet = 1e9; s.players[w.my_id].vehicle = h.id; s.players[w.my_id].pos = w.terrain.at(c)
	wr.parties = 1; s.rep = [-24.0, -4.0, 32.0, 0.0]; wr.last[0] = ["dig", -3]; wr.demands[0] = {what = "dig", id = h.id}; wr._set_out(0); var id: int = wr.bands.keys().back(); var b: Dictionary = wr.bands[id]; b.t = 0.0; wr._come(id, b); var l := wr.of_band(id); for i in l.size(): l[i].pos = c + Vector2.from_angle(i * 1.3) * (14.0 + 12.0 * (big - 1.0) / 4.0)
	get_viewport().disable_3d = true   # software Vulkan is slow
	while h.chain == 0 and t < 40.0: s.players[w.my_id].hp = 100.0; await get_tree().process_frame
	for q in ["hull", "wheel", "map", "market"]:
		if a.has("only") and not q in String(a.only).split(","): continue
		p.camera_owned = q == "wheel"; p.control = false; w.hud.visible = q != "hull"; if q == "wheel": p.riding.enter(h.id, h.pos, h.yaw); cam.fov = 60.0
		if q == "map": w.hud.open("map")
		if q == "market": w.hud.open("market"); w.hud.pages.market.tab = 2; w.hud.rebuild()
		var t0 := t
		while t - t0 < 1.5:
			get_viewport().disable_3d = t - t0 < 1.2; s.players[w.my_id].hp = 100.0; if q == "hull": cam.fov = 50.0; cam.look_at_from_position(w.terrain.at(c + Vector2(10, 10) * big) + Vector3.UP * 4.0 * big, w.terrain.at(c) + Vector3.UP * 1.2 * big)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q); print("SHOT chains %s: %s, %d links" % [q, w.feature("wrath").chained, w.feature("wrath")._mm.multimesh.visible_instance_count])
	get_tree().quit()
## `--shot beast`: one worm through everything it does, a picture at each of these moments: what it is doing, seconds into it, camera (right, up, back from
## where it comes up), what it looks at. `--only strike,slam`, `--sub old`, `--alone x` without the harvester, `--hp 600` for one that survives.
const BEAST := [["mound", "approach", 1.6, Vector3(-46, 3, 34), Vector3(0, 2, 12)], ["swell", "emerge", 0.35, Vector3(-46, 3, 14), Vector3(0, 8, 0)], ["breach", "emerge", 0.75, Vector3(-46, 3, 14), Vector3(0, 8, 0)], ["strike", "emerge", 1.12, Vector3(-46, 3, 14), Vector3(0, 8, 0)], ["thrown", "emerge", 1.3, Vector3(-46, 3, 14), Vector3(0, 8, 0)], ["rise", "emerge", 1.7, Vector3(-46, 3, 14), Vector3(0, 9, -4)], ["hang", "emerge", 2.6, Vector3(-46, 3, 14), Vector3(0, 9, -6)], ["fall", "emerge", 3.6, Vector3(-46, 3, 14), Vector3(0, 8, -8)], ["over", "emerge", 3.2, Vector3(-40, 5, 20), Vector3(0, 3, 0)], ["slam", "emerge", 4.4, Vector3(-46, 3, 14), Vector3(0, 6, -8)], ["after", "emerge", 4.95, Vector3(-46, 3, 14), Vector3(0, 6, -8)], ["crawl", "circle", 4.0, Vector3(-46, 14, -30), Vector3(0, 2, -14)], ["coil", "circle", 11.0, Vector3(-80, 60, 0), Vector3(-20, 0, 0)], ["dive", "leave", 1.5, Vector3(-60, 8, -30), Vector3(0, 2, -10)], ["down", "leave", 4.5, Vector3(-60, 8, -30), Vector3(0, 2, -10)], ["tail", "gone", 1.0, Vector3(-60, 8, -30), Vector3(0, 2, -10)], ["last", "gone", 4.0, Vector3(-60, 8, -30), Vector3(0, 2, -10)]]
func _beast() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; cam.fov = 55.0; var s := Net.sim; var o: Sim.Ent = s.ents.values().filter(func(x): return x.kind == "worm")[0]; var base := Transform3D(Basis(Vector3.UP, o.yaw), w.terrain.at(o.target)); p.pos = w.terrain.at(o.target + Vector2(200, 0)); s.worm_cd = 1e9; s.threat = -1e9; var id := o.id; var since := {}; var v := {}
	for q in BEAST:
		if a.has("only") and not q[0] in String(a.only).split(","): continue
		var k := 2.0 if o.sub == "old" else 1.0; var at := base; if q[1] in ["circle", "leave"]: at.origin = w.terrain.at(o.pos); at.basis = Basis(Vector3.UP, o.yaw)
		while true:
			if q[1] == "leave" and o.state == "circle": o.t = 40.0
			v = w.ents.view.get(id, {}); var now: String = v.get("state", "gone"); if not since.has(now) and (now != "gone" or since.has("leave")): since[now] = t
			if q[1] in ["circle", "leave"] and now in ["circle", "leave"] and q[1] != now: at.origin = w.terrain.at(v.pos); at.basis = Basis(Vector3.UP, v.yaw)
			if q[1] == "circle": at.origin = w.terrain.at(o.pos); at.basis = Basis(Vector3.UP, o.yaw)
			var e: Vector3 = at * (q[3] * k); e.y = maxf(e.y, w.terrain.height(e.x, e.z) + q[3].y); cam.look_at_from_position(e, at * (q[4] * k)); if q[1] != "gone" or not has_meta("eye"): pass
			else: cam.transform = get_meta("eye")
			if q[1] == "leave": set_meta("eye", cam.transform)
			if since.has(q[1]) and t - since[q[1]] >= q[2] or t > 200.0: break
			get_viewport().disable_3d = not since.has(q[1]) or t - since[q[1]] < q[2] - 1.3   # software Vulkan is slow: draw only what leads up to a picture
			await get_tree().process_frame
		var g: Array = w.ents.going; print("  %-7s %5.1f s  %s %.1f s  %s" % [q[0], t, v.get("state", "gone"), t - since.get(q[1], t), "" if g.is_empty() else "going: head %.1f over the sand, last ring %.1f" % [g[0].head.y - w.terrain.height(g[0].head.x, g[0].head.z), w.ents.worms.rings()[23].origin.y - w.terrain.height(w.ents.worms.rings()[23].origin.x, w.ents.worms.rings()[23].origin.z)]])
		get_viewport().disable_3d = false; if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0])
	print("SHOT beast"); get_tree().quit()
## Raiders have been through `Stage.base`: smelters, guns and walls lie there, others stand broken.
static func _wreck(s: Sim) -> void:
	var broken := {}; for k: String in ["smelter", "turret", "wall", "turbine", "assembler", "belt1"]: broken[k] = {smelter = 4, turret = 3, wall = 5, turbine = 2, assembler = 1, belt1 = 8}[k]
	for b: Factory.B in s.fac.all.values().duplicate(): if broken.get(b.type, 0) > 0 and b.pos.x > 7: broken[b.type] -= 1; s.construction.destroy(b, true)
	for b: Factory.B in s.fac.all.values(): if b.type in ["refinery", "silo"]: b.hp = b.maxhp * 0.4; s.construction.update(b)
	@warning_ignore("integer_division")
	for i in 60: s.repair.to_rubble(["wall", Vector2i(150 + i % 20, -120 + i / 20 * 6), 0, "", "", (Vector2(150 + i % 20, -120 + i / 20 * 6) + Vector2.ONE * 0.5) * Data.TILE])
## `--shot damage`: the card after a raid, the page and the map, in pictures that end in _card.png, _page.png and _map.png.
func _damage() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = true; cam = p.cam; var f := w.feature("damage"); var s := Net.sim; var out := String(a.out).trim_suffix(".png")
	var at := w.terrain.at(Vector2(46, 34)); p.pos = w.terrain.at(Vector2(52, 52)); cam.fov = 55.0; cam.look_at_from_position(at + Vector3(10, 11, 22), at)
	for i in 30: await get_tree().process_frame
	var lost := {}; var bill := {}; for r: Array in s.ruins: lost[r[0]] = lost.get(r[0], 0) + 1; var c := SimRepair.mend_cost(r, s.covenant); for k: String in c: bill[k] = bill.get(k, 0) + c[k]
	w.on_message("damage", [lost, bill]); await _snap(out + "_card")
	w.hud.open("damage"); await _snap(out + "_page")
	w.hud.open("map"); await _snap(out + "_map")
	print("SHOT damage rubble %d, shown %d" % [f.rows.size(), f._rubble.multimesh.visible_instance_count]); get_tree().quit()
func _snap(to: String) -> void:
	for i in 14: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(to + ".png"); print("SHOT ", to.get_file())
## `--shot lens`: the camera for pictures. The panel with your own figure from outside, the same view at another hour, through a wide and a long lens, with a
## near thing in focus, and what Save keeps of it. Pictures end in _panel.png and so on. `--only panel,blur` takes just those, `--at x,z` stands elsewhere.
func _camera_shot() -> void:
	var p := w.player; var f: Feature = w.feature("lens"); var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false); var at: PackedFloat64Array = String(a.get("at", "12,44")).split_floats(",")
	w.hud.visible = true; p.pos = w.terrain.at(Vector2(at[0], at[1])); p.yaw = float(a.get("yaw", "0.5")); p.body_yaw = p.yaw; p.pitch = -0.08; p.view.first_person = true; p.view.own_blend = 1.0; p.camera_owned = true; p.control = true
	var wait := func(k: int) -> void: RenderingServer.render_loop_enabled = false; for i in k: await get_tree().process_frame
	await wait.call(40); f.start(); var see := func(off: Vector3, to: Vector3) -> void: f.eye = f.held_in(p.pos + Basis(Vector3.UP, p.body_yaw) * off); var d: Vector3 = p.pos + Basis(Vector3.UP, p.body_yaw) * to - f.eye; f.yaw = atan2(-d.x, -d.z); f.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	var put := func(n: String, v: float) -> void: f._rows[n][0].value = v
	var mm := func(x: float) -> void: put.call("lens", f._at(x, f._widest, f.MM.y))
	var far := func(x: float) -> void: put.call("focus", f._at(x, f.NEAREST, f.FARTHEST))
	var drawn := func(_n: String) -> void: RenderingServer.render_loop_enabled = true; for i in int(a.get("frames", "8")): await get_tree().process_frame
	var snap := func(n: String) -> void:   # drawn only for the last frames before each picture, software Vulkan is slow
		if only and not n in only: return
		@warning_ignore("integer_division")
		await drawn.call(n); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT ", n, " at ", Time.get_ticks_msec() / 1000, " s"); RenderingServer.render_loop_enabled = false
	mm.call(24.0); see.call(Vector3(1.6, 1.7, -3.6), Vector3(0.0, 1.1, 0.0)); put.call("hour", 12.0); await snap.call("panel")
	put.call("hour", 18.4); await snap.call("dusk")
	put.call("hour", 10.0); see.call(Vector3(2.0, 2.2, -13.0), Vector3(0.0, 1.2, 0.0)); await snap.call("wide")
	mm.call(135.0); await snap.call("tele")
	mm.call(50.0); see.call(Vector3(0.9, 1.6, -2.4), Vector3(-0.5, 1.2, 0.0)); far.call(f.eye.distance_to(p.pos + Vector3.UP * 1.3)); put.call("blur", 0.8); await snap.call("blur")
	if only.is_empty() or "saved" in only:
		RenderingServer.render_loop_enabled = true; DirAccess.make_dir_recursive_absolute("user://shots"); var before := Array(DirAccess.get_files_at("user://shots")); await f.save()
		var new := Array(DirAccess.get_files_at("user://shots")).filter(func(q): return not q in before); if new: DirAccess.copy_absolute("user://shots/" + new[0], out + "_saved.png"); DirAccess.remove_absolute("user://shots/" + new[0]); print("SHOT saved")
	RenderingServer.render_loop_enabled = true; get_tree().quit()
## `--shot works`: every kind of machine in two rows, `--count` pictures `--step` seconds of clockwork apart. `--near miner,seller:1.5` goes close to one after the other, `--idle x` leaves them unfed, `--guns x` lets them fire, `--hurt x` has them half broken, `--grow x` shows them being built, `--wait 90` lets smoke rise first.
static var tiered := {}   ## see Stage.tiers
## `--shot tiers`: every building that has tiers, tier I in front, group by group: from near and from 30 m, by day and by night. `--only works,guard/far`,
## `--only day` or `night`, takes just those. Pictures end in _group_near_day.png and so on.
func _tiers() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = false; cam = p.cam; var out := String(a.out).trim_suffix(".png"); var only := Array(String(a.get("only", "")).split(",", false)); var ids := PackedInt32Array()
	for i in 3: await get_tree().process_frame
	for b: Factory.B in w.fac.all.values(): ids.append(b.id)
	var groups := tiered.keys(); var named := only.filter(func(q): return q.get_slice("/", 0) in groups); var dists := only.filter(func(q): return q.get_slice("/", q.get_slice_count("/") - 1) in ["near", "far"]); var times := only.filter(func(q): return q in ["day", "night"])
	for time: Array in [["day", 0.36], ["night", 0.93]]:
		if times and not time[0] in times: continue
		w.sky.clock = time[1]; w.st.clock = time[1]; Net.sim.clock = time[1]; w.sky._last = -1.0
		for g: String in groups:
			if named and not named.any(func(q): return q.get_slice("/", 0) == g): continue
			for far in ["near", "far"]:
				if dists and not dists.any(func(far_end): return far_end.ends_with(far)): continue
				var q: Array = tiered[g]; var at := w.terrain.at(q[0]) + Vector3.UP * 1.0; var dist: float = 30.0 if far == "far" else clampf(maxf(q[1] * 0.6, q[2] * 1.05), 15.0, 30.0)
				var dir := Vector3(0.22, 0.6 if far == "far" else 0.72, 1.0).normalized(); cam.fov = 55.0; cam.look_at_from_position(at + dir * dist, at); p.pos = at + dir * (dist + 8.0); w.builds.clock += 3.0
				var end := t + 1.5
				RenderingServer.render_loop_enabled = false   # only the last frames are seen. There are no GPU particles here that would need the others
				while t < end: w.builds.set_active(ids); await get_tree().process_frame
				RenderingServer.render_loop_enabled = true; for i in 4: w.builds.set_active(ids); await get_tree().process_frame
				await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s_%s_%s.png" % [out, g, far, time[0]]); print("SHOT tiers %s_%s_%s at %d ms" % [g, far, time[0], Time.get_ticks_msec()])
	print("SHOT tiers draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); get_tree().quit()
func _works() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = false; cam = p.cam; var ids := PackedInt32Array(); var n := int(a.get("count", "2")); var step := float(a.get("step", "0.8")); var out := String(a.out).trim_suffix(".png")
	for i in 3: await get_tree().process_frame
	p.pos = w.terrain.at(Vector2(0, 118)); for b: Factory.B in w.fac.machines: ids.append(b.id); if a.has("hurt"): b.hp = b.maxhp * 0.3; w.builds.activate(b.id)
	for wanted in String(a.get("near", "all")).split(","):
		var at := Vector3(0, w.terrain.height(0, 60), 60); var from := Vector3(0, 17, 40); cam.fov = 50; for b: Factory.B in w.fac.all.values(): if b.type == wanted.get_slice(":", 0): at = b.data.xf.origin + Vector3.UP * (b.size * 0.8 + 0.5); from = Vector3(1.2, 0.8, 2.0) * (b.size * 1.5 + 0.8) * (float(wanted.get_slice(":", 1)) if ":" in wanted else 1.0); cam.fov = 40; break
		var kind := wanted.get_slice(":", 0); var k_ := float(wanted.get_slice(":", 1)) if ":" in wanted else 1.0; var found := w.statics.filter(func(q): return q[0] == kind)   # what the land itself has: veins, rock1, ribs, stones, rubble
		if kind in ["ribs", "stones"]: for l in w.tv.lying: if l[3] == {ribs = 2, stones = 0}[kind] and l[1] > 0: found.append([kind, l[0].get_instance_transform(0).translated(l[4])])
		if kind == "rubble": var f := w.feature("damage"); f.take([Net.sim.ruins, []]); f.step(0.0)
		if kind == "rubble": for r in w.ruins(): found.append([kind, Transform3D(Basis(), w.terrain.at(r[5]))])
		if kind == "thorn": var l := w.feature("land"); var on := w.fac.all.values().filter(func(b): return b.type == "belt1").slice(4, 9); l.on("thorns", [on.map(func(b): return b.id), []]); l._young.clear(); l.step(0.0); found.append([kind, on[2].data.xf])
		if found: found.sort_custom(func(x, y): return x[1].origin.length() < y[1].origin.length()); at = found[0][1].origin + Vector3.UP * 0.6; from = Vector3(2.6, 1.7, 5.2) * k_; cam.fov = 45; p.pos = at + from * 1.4
		cam.look_at_from_position(at + from, at); w.builds.clock += 6.0
		for k in n:
			if k: w.builds.clock += step; w.builds.wind += step * 1.3
			if a.has("guns"): for id in w.builds.guns: var c := w.terrain.at((w.fac.all[id] as Factory.B).center()); var to := c + Vector3(9.0 - k * 5.0, 1.0, 20.0); var m := w.builds.fired(c, to); w.fx.beam(m, to, Color(1.0, 0.5, 0.2), 0.03, 0.12)
			if k == 0: for i in int(a.get("wait", "0")): w.builds.set_active(ids); await RenderingServer.frame_post_draw
			if wanted.begins_with("door") and k: p.pos = at + Vector3(0, 0, 3)
			for i in 3:
				if a.has("grow"): for id in ids: w.builds.young[id] = 0.12 + 0.75 * k / n
				w.builds.set_active(PackedInt32Array() if a.has("idle") else ids); await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [out, wanted.get_slice(":", 0), k])
	print("SHOT works draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); get_tree().quit()
## `--shot tower`: the Tower of Babel from its foot, from across the garden, from as high as anybody flies, by night, and while it is built and taken down. `--only foot,far` takes just those.
const TOWER := {foot = [0.36, Vector3(-15, 1.7, 14), Vector3(0, 13, 0), 75, 1.0], up = [0.36, Vector3(-9, 1.7, 9), Vector3(0, 60, 0), 75, 1.0], far = [0.33, Vector3(-330, 40, 260), Vector3(0, 150, 0), 60, 1.0], high = [0.40, Vector3(70, 215, 90), Vector3(0, 268, 0), 70, 1.0],
	night = [0.95, Vector3(-60, 6, 80), Vector3(0, 100, 0), 80, 1.0], rise = [0.36, Vector3(-120, 20, 150), Vector3(0, 130, 0), 85, 0.35], fall = [0.36, Vector3(-120, 20, 150), Vector3(0, 130, 0), 85, -0.5]}
func _tower() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = false; cam = p.cam; var b: Factory.B = w.fac.all.values().filter(func(x): return x.type == "seller")[0]; var foot: Vector3 = b.data.xf.origin; p.pos = foot + Vector3(-20, 0, 24)
	for n: String in TOWER:
		if a.has("only") and not n in String(a.only).split(","): continue
		var q: Array = TOWER[n]; w.sky.clock = q[0]; w.st.clock = q[0]; Net.sim.clock = q[0]; w.sky._last = -1.0; cam.fov = q[3]; cam.look_at_from_position(foot + q[1], foot + q[2]); w.builds.young.erase(b.id); w.builds.sinking.erase(b.id); var end := t + 2.5
		while t < end:
			RenderingServer.render_loop_enabled = t > end - 0.2; w.builds.set_active(PackedInt32Array([b.id]))   # nobody looks until the last moment. Needs --fixed-fps
			if q[4] > 0.0 and q[4] < 1.0: w.builds.young[b.id] = q[4]
			elif q[4] < 0.0: w.builds.sinking[b.id] = [b, -q[4]]
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % n); print("SHOT tower ", n, ", triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
## `--shot stream`: goods afloat on all three streams and round their bends. `--count` pictures `--step` seconds apart, `--eye x,y,z,lx,ly,lz` from the first bend. `--walk x,z,x2,z2,seconds` sends somebody there and back, `--river x` goes to a river instead. `--self x` sees it through their eyes, `--cut x` lets them strike.
var _root := Vector2(36, 78)
## Where a river near the middle is about knee deep over a few metres.
func _ford() -> Vector2:
	var best := Vector2.ZERO; var low := 1e9; var g: float = w.garden.level
	for i in range(-60, 61): for j in range(-60, 61):
		var q := Vector2(i, j) * 8.0; var off := 0.0; if absf(g - w.terrain.height(q.x, q.y) - 0.5) > 0.3: continue
		for m in 8: var e := q + Vector2.from_angle(m * PI / 4.0) * 6.0; off += absf(g - w.terrain.height(e.x, e.y) - 0.5)
		off += q.length() * 0.002; if off < low: low = off; best = q
	print("FORD ", best, " ", low); return best
## The scarlet cord: a post, the cords over the works, the ghost of a new one, somebody who rides, and the ride through their eyes. --only post,ghost,ride,eyes,far
func _cords() -> void:
	var p := w.player; p.camera_owned = false; p.control = false; w.hud.visible = o_hud(); cam = p.cam; cam.fov = 55; var f := w.feature("cords"); var only := String(a.get("only", "")).split(",", false); var l: Array = Stage.CORDS; var at := func(tile: Vector2i, up := 0.0) -> Vector3: return w.terrain.at(Vector2(tile) * 2.0 + Vector2.ONE) + Vector3.UP * up
	p.pos = at.call(l[0]); get_viewport().disable_3d = true; while t < float(a.get("after", 6.0)): await get_tree().process_frame
	for q: Array in [["post", l[1], Vector3(3.6, 1.9, 5.2), Vector3(0, 2.5, 0)], ["ghost", l[3], Vector3(3.0, 2.6, 13.0), Vector3(8.0, 0.0, 1.0)], ["ride", l[0], Vector3(9, 2.0, 7.5), Vector3(13, 2.4, 0)], ["eyes", l[0], Vector3.ZERO, Vector3.ZERO], ["far", l[1], Vector3(-30, 16, 60), Vector3(10, 0, 0)]]:
		if only.size() and not q[0] in only: continue
		get_viewport().disable_3d = true; p.builder.build = ""; if p.bound: f.let_go(false)
		p.pos = at.call(q[1]) + Vector3(-3, 0, 3)
		if q[0] == "ghost": p.pos = at.call(l[3]) + Vector3(3.6, 0, 9.0); p.yaw = -0.4; p.control = true; p.builder.set_build("cord")   # what is wished for stands where the camera looks
		if q[0] in ["ride", "eyes"]:
			var x: Vector3 = at.call(l[0]); var y: Vector3 = at.call(l[1]); p.view.first_person = q[0] == "eyes"; p.camera_owned = p.view.first_person; p.pos = x.lerp(y, 0.12); p.yaw = atan2(-(y - x).x, -(y - x).z); p.body_yaw = p.yaw; p.pitch = float(a.get("pitch", 0.05)); p.vel = Vector3.ZERO; p.control = true; f._fresh(); f.hold(Cords.key(l[0], l[1]), 0.12 if l[0] < l[1] else 0.88); p.control = false; var t0 := t
			while t - t0 < 0.9: await get_tree().process_frame
		if not p.camera_owned: var c: Vector3 = at.call(q[1]); cam.look_at_from_position(c + q[2], c + q[3])
		get_viewport().disable_3d = false; for i in 6: await get_tree().process_frame; if not p.camera_owned and q[0] == "ride": var c := p.pos; cam.look_at_from_position(c + Vector3(3.6, 1.2, 4.6), c + Vector3(1.0, 1.6, 0))
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0]); print("SHOT %s %s" % [q[0], p.pos])
	get_tree().quit()
## `--shot swift`: fast feet by the real keys, you and 0.35 s behind you a friend as the net brings them. One picture per row, where the eye goes along:
## where it is, keys (^ sneak, > dash, _ jump), m/s one comes with, seconds until the picture, the eye from the body: ahead, up, to the right. `--only slide,hall_l`,
## `--own` through your own eyes, `--count 4 --step 0.05` several in a row.
const SWIFT := {slide = ["flat", "W^", 10.0, 0.5, Vector3(0.9, 1.2, 3.2)], slide_down = ["hill", "W^", 11.0, 0.5, Vector3(1.2, 1.2, 3.8)],
	cliff_l = ["cliff_l", "W", 8.5, 0.5, Vector3(1.6, 0.9, 3.6)], cliff_r = ["cliff_r", "W", 8.5, 0.5, Vector3(1.6, 0.9, -3.6)], hall_l = ["hall_l", "W", 8.5, 0.5, Vector3(1.6, 0.9, 3.6)], hall_r = ["hall_r", "W", 8.5, 0.5, Vector3(1.6, 0.9, -3.6)],
	surf_l = ["ramp_l", "A", 12.0, 0.6, Vector3(1.6, 1.0, 4.2)], surf_r = ["ramp_r", "D", 12.0, 0.6, Vector3(1.6, 1.0, -4.2)],
	dash_w = ["flat", "W>", 6.0, 0.14, Vector3(1.4, 1.5, 3.4)], dash_s = ["flat", "S>", 0.0, 0.14, Vector3(1.4, 1.5, 3.4)], dash_a = ["flat", "A>", 0.0, 0.14, Vector3(1.4, 1.5, 3.4)], dash_d = ["flat", "D>", 0.0, 0.14, Vector3(1.4, 1.5, 3.4)], dash_air = ["air", "W>", 8.0, 0.16, Vector3(1.4, 0.8, 3.6)],
	vault_low = ["low", "W_", 6.0, 0.12, Vector3(0.9, 1.2, 3.6)], vault_high = ["high", "W_", 6.0, 0.2, Vector3(0.9, 1.4, 3.8)], cord = ["cord", "W", 8.0, 0.8, Vector3(0.6, 1.2, 3.8)], cord_off = ["cord", "W_", 8.0, 0.75, Vector3(0.6, 1.2, 3.8)],
	climb = ["face", "W", 0.0, 2.4, Vector3(-2.6, 0.9, 2.6)]}
func _swift() -> void:
	var p := w.player; var s := Net.sim; var o: Sim.P = s.players[2]; w.looks[2] = o.guise; w.ents.dress(2); w.hud.visible = o_hud(); cam = p.cam; p.view.dist = float(a.get("dist", "4.4")); var only := String(a.get("only", "")).split(",", false); var own := a.has("own"); Settings.v.eyes = own; p.view.first_person = own; p.camera_owned = own; p.view.own_blend = float(own)
	var line := []; var note := func() -> void:
		line.append([p.pos, p.body_yaw, p.yaw, p.pitch, p.anim, int(p.dodge_t > 0.0)]); o.stamp = s.time; if line.size() > 10: line.pop_front()
		var q: Array = line[0]; o.pos = q[0]; o.yaw = q[1]; o.look = q[2]; o.pitch = q[3]; o.anim = q[4]; o.moving = true
	var eye := [Vector3.ZERO, Vector3.FORWARD]; var see := func() -> void:
		if own: return
		var way: Vector3 = eye[1]; var e: Vector3 = p.pos + way * eye[0].x + Vector3.UP * eye[0].y + way.cross(Vector3.UP) * eye[0].z; e.y = maxf(e.y, w.terrain.height(e.x, e.z) + 0.5); cam.near = 0.05; cam.fov = 55.0; cam.look_at_from_position(e, p.pos + Vector3.UP * 0.9 - way * 1.2)
	RenderingServer.frame_pre_draw.connect(see); p.control = false; RenderingServer.render_loop_enabled = false; while t < 3.0 or not w.figs.dressed(): note.call(); await get_tree().process_frame
	for n: String in SWIFT:
		if only.size() and not n in only: continue
		var q: Array = SWIFT[n]; var on := _swift_place(q[0]); if on.is_empty(): print("SHOT swift %s: no such place" % n); continue
		var way: Vector3 = on[1]; var keys: Array = []; for k in String(q[1]): if k in "WASD": keys.append(OS.find_keycode_from_string(k))
		for i in 2:   # once to have the land there, then in earnest
			p.unbind(); p.gait.spend(-9.0); p.pos = on[0]; p.vel = Vector3.ZERO; p.grounded = false; p.dodge_t = 0.0; p.yaw = atan2(-way.x, -way.z); p.body_yaw = p.yaw; p.walk.yaw_was = p.yaw; p.pitch = -0.08; line.clear(); if i: break
			p.control = false; w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true); for k in 30: p.pos = on[0]; p.vel = Vector3.ZERO; note.call(); await get_tree().process_frame
		p.control = true; p.vel = way * float(q[2]) + (on[2] as Vector3); p.grounded = q[0] in ["flat", "hill", "low", "high"]; for k in keys + [KEY_SHIFT] + ([KEY_C] if "^" in q[1] else []): _key(k, true)
		var toward: Vector3 = way.rotated(Vector3.UP, {W = 0.0, A = PI * 0.5, S = PI, D = -PI * 0.5}[String(q[1])[0]]) if ">" in q[1] else way
		if ">" in q[1]: p.deeds.command("roll")
		if q[0] == "cord": w.feature("cords")._fresh(); w.feature("cords").hold(on[3], on[4])
		var t0 := t; var jumped: bool = q[0] in ["flat", "hill", "air"]; eye[0] = q[4]; eye[1] = toward; for shot in int(a.get("count", 1)):
			var till := t0 + float(a.get("at", q[3])) + shot * float(a.get("step", 0.05)) + (4.0 if q[0] in ["low", "high"] and not jumped else 0.0)
			while t < till - 0.001:
				RenderingServer.render_loop_enabled = till - t < 0.07 and (jumped or q[0] not in ["low", "high"]); if "_" in q[1] and not jumped and (q[0] != "cord" and _swift_near(way) or q[0] == "cord" and t - t0 > 0.55): jumped = true; p.deeds.command("jump"); if q[0] != "cord": t0 = t; till = t0 + float(a.get("at", q[3])) + shot * float(a.get("step", 0.05))
				if p.gait.mode() == NativeGait.SURF or p.gait.mode() == NativeGait.WALL and q[0].begins_with("cliff"): var f: Vector4 = w.terrain.nat.face(p.pos.x, p.pos.z); var u := Vector3(f.z, 0, -f.x).normalized(); way = u * signf(u.dot(way)); p.yaw = atan2(-way.x, -way.z); eye[1] = way
				note.call(); await get_tree().process_frame
				if t - t0 > 4.0: break
			RenderingServer.render_loop_enabled = true; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s%s%s.png" % ["own_" if own else "", n, "_%02d" % shot if a.has("count") else ""])
			var r: Dictionary = w.ents.people[2]; print("SHOT swift %s: mode %d pose %d, %.1f m/s, feet %.2f up, friend pose %d %.1f m away, eye %.2f over the feet" % [n, p.gait.mode(), p.anim & 31, p.vel.length(), p.pos.y - w.terrain.height(p.pos.x, p.pos.z), r.get("act", -1), (r.at as Vector3).distance_to(p.pos), cam.global_position.y - p.pos.y])
		RenderingServer.render_loop_enabled = false; for k in keys + [KEY_SHIFT, KEY_C]: _key(k, false)
	RenderingServer.render_loop_enabled = true; get_tree().quit()
## Is what one climbs over near enough to jump?
func _swift_near(way: Vector3) -> bool: return w.player.ground.surface(w.player.pos + way * 0.9).size() > 2
## [where one comes from, which way, m/s besides that way, cord, how far along it] for a row of SWIFT, or [].
func _swift_place(k: String) -> Array:
	var flat := w.terrain.at(Vector2(41, 92)); var ahead := Vector3(0, 0, -1); var side := -1.0 if k.ends_with("_l") else 1.0; var tile := Factory.tile(flat)
	match k.get_slice("_", 0):
		"flat": return [flat, ahead, Vector3.ZERO]
		"air": return [flat + Vector3.UP * 1.6, ahead, Vector3.ZERO]
		"hall":
			return [Vector3((tile.x + 6) * 2.0 - side * 0.75, flat.y + 1.0, flat.z), ahead, Vector3(0, 2.5, 0)]
		"low", "high":
			var b: Factory.B = w.fac.at(tile + Vector2i(-6 if k == "low" else -10, -3)); if b == null: return []
			return [Vector3(b.center().x, flat.y, b.center().y + b.size + 3.5), ahead, Vector3.ZERO]
		"cord": var l: Array = Stage.CORDS; var x := w.terrain.at(Vector2(l[0]) * 2.0 + Vector2.ONE); var y := w.terrain.at(Vector2(l[1]) * 2.0 + Vector2.ONE); return [x.lerp(y, 0.12) + Vector3.UP, ((y - x) * Vector3(1, 0, 1)).normalized(), Vector3.ZERO, Cords.key(l[0], l[1]), 0.12 if l[0] < l[1] else 0.88]
	var r := RandomNumberGenerator.new(); r.seed = int(a.get("place", 7)); var nat := w.terrain.nat; var lo: float = {cliff = 0.14, face = 0.12, ramp = 0.42, hill = 0.86}[k.get_slice("_", 0)]; var hi: float = {cliff = 0.32, face = 0.30, ramp = 0.66, hill = 0.96}[k.get_slice("_", 0)]
	for i in 80000:
		var from := Vector2(r.randf_range(-700, 700), r.randf_range(-700, 700)); var f: Vector4 = nat.face(from.x, from.y); if f.y < lo or f.y > hi or w.terrain.wet(from.x, from.y): continue
		var out := Vector2(f.x, f.z).normalized(); var go := out if k == "hill" else out.orthogonal() * -side; var good := true; var at := from
		for m in 14:
			f = nat.face(at.x, at.y); var n := Vector2(f.x, f.z).normalized(); if f.y < lo or f.y > hi or n.dot(out) < 0.85: good = false; break
			if k != "hill" and ((nat.face(at.x + n.x * 8.0, at.y + n.y * 8.0) as Vector4).w > f.w - 4.0 or (nat.face(at.x - n.x * 3.0, at.y - n.y * 3.0) as Vector4).w < f.w + 3.0): good = false; break
			at += (n if k == "hill" else n.orthogonal() * -side)
		if good and k.begins_with("face"): return [Vector3(from.x + out.x * 0.6, w.terrain.height(from.x + out.x * 0.6, from.y + out.y * 0.6) + 0.3, from.y + out.y * 0.6), Vector3(-out.x, 0, -out.y), Vector3.ZERO]
		if good: var y: float = (nat.face(from.x, from.y) as Vector4).w; return [Vector3(from.x + out.x * 0.6, y, from.y + out.y * 0.6) if k.begins_with("cliff") else Vector3(from.x, y + (0.0 if k == "hill" else 0.3), from.y), Vector3(go.x, 0, go.y), Vector3(-out.x, 2.0, -out.y) if k.begins_with("cliff") else Vector3.ZERO]
	return []
func _stream() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = false; cam = p.cam; if a.has("river"): _root = _ford()
	p.pos = w.terrain.at(_root + Vector2(-6, 18)); if a.has("river"): w.garden.update(p.pos, 0.0, true); w.tv.update(p.pos, 0.0)
	var q := String(a.get("eye", "4,3.2,13,-1,0,2")).split_floats(","); var h: float = w.garden.level if a.has("river") else w.terrain.height(36, 78); cam.fov = 45
	cam.look_at_from_position(Vector3(_root.x + q[0], h + q[1], _root.y + q[2]), Vector3(_root.x + q[3], h + q[4], _root.y + q[5])); get_viewport().disable_3d = true; var t0 := t; var last := float(a.get("after", 9))
	for k in int(a.get("count", 1)):
		while t - t0 < last + k * float(a.get("step", 0.2)): get_viewport().disable_3d = t - t0 < last - 0.4; _wade(p, t - t0); await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%02d.png" % k)
	print("SHOT stream"); get_tree().quit()
func _wade(p: Player, s: float) -> void:
	if not a.has("walk"): return
	var q := String(a.walk).split_floats(","); var u := fposmod(s / q[4], 2.0); var from := _root + Vector2(q[0], q[1]); var to := _root + Vector2(q[2], q[3]); if u > 1.0: u -= 1.0; var o := from; from = to; to = o
	var d := (to - from).normalized(); var at := from.lerp(to, u); p.puppet = not a.has("self"); p.view.first_person = not p.puppet; p.camera_owned = p.view.first_person; p.pos = Vector3(at.x, 0, at.y); p.pos.y = w.terrain.height(at.x, at.y); p.pos.y = p.ground.surface(p.pos)[0]; p.yaw = atan2(-d.x, -d.y); p.body_yaw = p.yaw; p.pitch = float(a.get("pitch", -0.75)); p.ground_speed = from.distance_to(to) / q[4]
	p.vel = Vector3(d.x, 0, d.y) * p.ground_speed; p.weapon = int(a.has("cut")); if a.has("cut") and p.act == 0: p.blade.attack(true)
func _cabs() -> void:
	var p := w.player; w.hud.visible = o_hud(); Settings.v.cab = not a.has("outside"); var only := String(a.get("only", "")).split(",", false); var draw := func(on: bool) -> void: RenderingServer.render_loop_enabled = on
	draw.call(false); while w.ents.view.size() < 7: p.pos = w.terrain.at(Data.erg_center(0)); await get_tree().process_frame
	for kind: String in Cockpit.CABS:
		var e: Dictionary = w.ents.view.values().filter(func(x): return Cockpit.which(x) == kind)[0]; var home: Vector2 = e.pos; var air: bool = kind in Data.FLIES
		for q in CAB:
			if only.size() and not kind in only and not kind + "/" + q[0] in only or only.is_empty() and q[0] == "dock" or q[0] == "dig" and air or q[0] == "dock" and kind != "airlifter": continue
			var on := home; if q[0] == "dock": on = w.ents.view.values().filter(func(x): return x.sub == "leviathan")[0].pos + Vector2(3, 3)
			draw.call(false); if p.vehicle: p.riding.enter(0, on, 0.5)
			Net.sim.clock = q[1]; w.st.clock = q[1]; w.sky.clock = q[1]; w.sky._last = -1.0; e.pos = on; e.yaw = 0.5; p.riding.enter(e.id, on, 0.5); if air: p.vy = w.terrain.height(on.x, on.y) + float(q[6]); w.ents.ride.take(on, 0.5, p.vy); e.x = p.vy; e.yy = p.vy; e.power = 1.0; e.gear = 1.0
			var keys: Array = []; for k in String(q[2]): if k != "!": keys.append(OS.find_keycode_from_string(k))
			if q[2] == "!": p.dig = true
			for k in keys: _key(k, true)
			p.pitch = q[5]; var end := t + float(q[3]); var turned := false
			while t < end:
				await get_tree().process_frame; if q[0] == "dock" and not turned: turned = true
				if air and q[0] != "day": p.yaw = 0.5 + deg_to_rad(q[4]) if q[0] == "turn" else p.yaw
				elif not turned and t > end - 0.3: turned = true; p.yaw += deg_to_rad(q[4])
			if air and q[0] in ["left", "right", "back"]: p.yaw = p.vyaw + deg_to_rad(q[4])
			if DisplayServer.get_name() == "headless": print("SHOT %s %s at %.1f m/s, eye %s" % [kind, q[0], p.vspd, p.cab.eye.origin - e.node.position]); for k in keys: _key(k, false)
			if DisplayServer.get_name() == "headless": continue
			w.tv.update(w.cam_pos(), 0.0); draw.call(true); for i in 4: await get_tree().process_frame
			for i in int(a.get("row", "0")):   # some in a row, to look at frame generation. "m": made, not drawn
				await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s_%s_%02d%s.png" % [kind, q[0], i, "" if w.between.fresh or w.between.n < 2 else "m"]); await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s_%s.png" % [kind, q[0]]); print("SHOT %s %s at %.1f m/s, %d draws, %d triangles" % [kind, q[0], p.vspd, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			for k in keys: _key(k, false)
	get_tree().quit()
func _key(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
func _eyes() -> void:
	var p := w.player; p.control = false; w.hud.visible = o_hud(); p.pos = w.terrain.at(Vector2(0, 178)); p.yaw = PI; p.body_yaw = PI; p.view.first_person = true; p.view.own_blend = 1.0
	for q in EYES:
		if a.has("only") and not q[0] in String(a.only).split(","): continue
		p.weapon = q[1]; p.pose = q[1] << 5; p.pitch = q[4]; var e := t + (0.7 if not a.has("quick") else 0.35)
		while t < e: await get_tree().process_frame; _go(p, q[5])
		p.pose = q[2] | (q[1] << 5); e = t + q[3]
		while t < e: await get_tree().process_frame; _go(p, q[5])
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0])
	get_tree().quit()
## `--shot dye`: a lily through your own eyes with the key held, you from behind once it is let go, then every raiment in that colour with cloak and wrap, and the page.
## Your own arms with sword and with empty hands before and after. Last, somebody in a bed of lilies who has taken their colour. `--only lilies`: just that.
const LILY := Vector2i(3, 88)
func _dye() -> void:
	var p := w.player; var f := w.feature("dye"); var out := String(a.out).trim_suffix(".png"); w.hud.visible = true; p.pos = w.terrain.at(Vector2(9.0, 187.5)); p.yaw = 0.0; p.body_yaw = 0.0; p.view.first_person = true; p.view.own_blend = 1.0
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, n])
	var wait := func(n: int) -> void: for i in n: await get_tree().process_frame
	var own := func(n: String) -> void:
		var had := p.pitch; var yaw := p.yaw; p.control = false; p.view.first_person = true; p.view.own_blend = 1.0
		for q in EYES.filter(func(e): return e[0] in ["heavy1", "use"]):
			p.weapon = q[1]; p.pose = q[1] << 5; p.pitch = q[4]; var e := t + 0.35
			while t < e: await get_tree().process_frame
			p.pose = q[2] | (q[1] << 5); e = t + q[3]
			while t < e: await get_tree().process_frame
			await snap.call("%s_%s" % [n, "sword" if q[1] else "hands"])
		p.weapon = 0; p.pose = 0; p.pitch = had; p.yaw = yaw; p.control = true; await wait.call(20)
	if a.get("only", "") == "lilies": await _lilies(snap, wait); print("SHOT dye"); get_tree().quit(); return
	await own.call("before")
	var stem := w.terrain.at((Vector2(LILY) + Vector2(0.55, 1.0)) * 2.0) + Vector3.UP * 2.4; for i in 12: var d := stem - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length()); await get_tree().process_frame
	f.command("dye"); await wait.call(14); await snap.call("held"); _reads(f); f.released("dye"); p.view.first_person = false; p.view.dist = 3.2; await wait.call(12); await snap.call("worn")
	var mine := World.mine(); await own.call("after"); w.hud.visible = false; p.control = false; p.camera_owned = false; p.puppet = true; p.pitch = 0.0; p.pose = 0
	for r in Look.ROBES.size():
		var l := mine.duplicate(); l[Look.ROBE] = r; l[Look.CLOAK] = 1; l[Look.CROWN] = 5 + r % 2; w.wear(l); p.cam.fov = 36.0; p.cam.look_at_from_position(p.pos + Vector3(1.7, 1.4, -3.4).rotated(Vector3.UP, p.body_yaw), p.pos + Vector3.UP * 0.95)
		await wait.call(4); while not w.figs.dressed(): await get_tree().process_frame
		await wait.call(8); await snap.call(Look.ROBES[r][1].to_lower())
	w.hud.visible = true; p.puppet = false; p.camera_owned = true; w.hud.open("likeness"); w.hud.cur.glass.go(4); p.view.glass_blend = 1.0; await wait.call(24); await snap.call("page"); w.hud.close(); await _lilies(snap, wait)
	print("SHOT dye"); get_tree().quit()
## The eye of the dye must have read what stands on the screen. Here the picture may be fetched, in the game never.
func _reads(f: Feature) -> void:
	@warning_ignore("integer_division")
	var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGBA8); var n := Vector2i(DyeEye.N, DyeEye.N); var c := Look.robe_of(Look.dyed(World.mine(), Look.mean(im.get_region(Rect2i((im.get_size() - n) / 2, n)).get_data()))); print("DYE %s, on the screen %s" % [f.colour.to_html(false), c.to_html(false)])
	if maxf(maxf(absf(c.r - f.colour.r), absf(c.g - f.colour.g)), absf(c.b - f.colour.b)) > 0.05: push_error("the dye reads another colour than the screen has")
## The thickest bed of lilies near the spawn. The colour comes from one of them, with the key, like any other.
func _lilies(snap: Callable, wait: Callable) -> void:
	var p := w.player; var f := w.feature("dye"); var all := PackedVector3Array(); var side: float = Garden.LAYERS[3][0]
	for i in range(-14, 15):
		for j in range(-14, 15):
			var L: Array = w.garden.nat.field(3, i, j, side, 1.0, null)
			for k in range(0, L.size(), 2):
				if Garden.KIND[L[k]] == "lily": var v: PackedFloat32Array = L[k + 1]; for q in range(0, v.size(), 12): all.append(Vector3(v[q + 3] + (i + 0.5) * side, v[q + 7], v[q + 11] + (j + 0.5) * side))
	var best := Vector3.ZERO; var most := -1
	for q in all:
		var n := 0; for o in all: if q.distance_squared_to(o) < 16.0: n += 1
		if n > most: most = n; best = q
	print("LILIES %d round %s" % [most, best]); w.hud.visible = false; p.puppet = false; p.camera_owned = true; p.control = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(Vector2(best.x, best.z + 1.3)); await wait.call(30)
	for i in 12: var d := best + Vector3.UP * 0.62 - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length()); await get_tree().process_frame
	w.hud.visible = true; f.command("dye"); await wait.call(14); await snap.call("lily_held"); _reads(f); f.released("dye"); w.hud.visible = false; var l := World.mine(); l[Look.CLOAK] = 0; l[Look.ROBE] = 3; w.wear(l)
	p.yaw = PI; p.body_yaw = PI; p.control = false; p.camera_owned = false; p.puppet = true; p.view.first_person = false; p.view.own_blend = 0.0; p.pitch = 0.0; p.pos = w.terrain.at(Vector2(best.x, best.z)); p.cam.fov = 45.0
	for q in [["lilies", 4.5], ["lilies_far", 16.0]]: var e := w.terrain.at(Vector2(best.x + q[1] * 0.3, best.z + q[1])); e.y = maxf(e.y, p.pos.y) + 1.6; p.cam.look_at_from_position(e, p.pos + Vector3.UP * 0.9); await wait.call(24); await snap.call(q[0])
## `--shot people`: eight at a time, each at something else, one picture every tenth of a second. Model, action, tool, speed, seconds between the starts, how long it lasts.
const PEOPLE := [[0, 0, 0, 4.0, 9.0, 9.0], [1, 0, 1, 6.5, 9.0, 9.0], [0, 8, 2, 0.0, 9.0, 9.0], [0, 5, 1, 0.0, 1.2, 0.62], [1, 4, 1, 0.0, 0.8, 0.27], [0, 13, 0, 5.0, 1.2, 0.72], [1, 11, 1, 0.0, 9.0, 9.0], [2, 6, 1, 0.0, 9.0, 9.0]]
func _people() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; var ids := []; var at := Vector2(0, 178); p.pos = w.terrain.at(at + Vector2(0, 40)); cam.fov = 34.0; var mid := w.terrain.at(at)
	for q in PEOPLE: ids.append(w.figs.nat.spawn(q[0], 1.18 if q[0] == 2 else 1.0))
	var eye := w.terrain.at(at + Vector2(0, 15.5)); eye.y = maxf(eye.y, mid.y) + 2.0; cam.look_at_from_position(eye, mid + Vector3(0, 0.9, 0)); var begun := t; var n := 0; var when := 2.0
	while n < int(a.get("frames", 10)):
		await get_tree().process_frame; var s := t - begun; if s < 0.5: continue
		for i in PEOPLE.size():
			var q: Array = PEOPLE[i]; var k := fmod(s - 1.6 + 9.0, q[4]) if q[4] < 9.0 else s - 1.9; var on: bool = k >= 0.0 and k < q[5]; var o := w.terrain.at(at + Vector2(i * 1.9 - 6.6, 0)); var yaw := -PI * 0.5 + 0.5 * float(q[3] == 0.0)
			if q[3] > 0.0: o = w.terrain.at(Vector2(o.x, o.z) + Vector2((s - 2.45) * q[3], -1.5 * (1 + i % 2)))
			if q[1] == 13 and on: o.y += maxf(0.0, 6.8 * k - 9.5 * k * k)
			w.figs.nat.put(ids[i], o, yaw, yaw, q[1] if on else 0, q[3], 0.0, q[2], float(i % 4 + 1) if q[0] else 0.0, 0.0)
		if s < when: continue
		when += 0.1; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%d.png" % n); n += 1
	get_tree().quit()
## Five evenings of a chronicle, and for the window three pages, one of them written.
func tale(q: String) -> void:
	var f := w.feature("chronicles"); var r := RandomNumberGenerator.new(); r.seed = 4; var long := "Bartholomew the Meekest o"; var say := func(k: String, who: String, x: Array, day: int) -> String: return Verses.say(k, who, x, 12, day, r)
	if q == "reading": f._tell(9, [say.call("called", long, [long], 9)], 0); return
	for i in 5: f._tell(77 + i, [["joined", []], ["starved", []], ["research", ["hooks"]], ["friend_sold", [long]], ["horn_eaten", []], ["giant_lost", ["leviathan"]]].slice(0, 2 + i % 5).map(func(k): return say.call(k[0], ["Ilyra", long][i % 2], k[1], 77 + i)), 0)
	f._lines.clear(); if f.pages.is_empty(): for i in 3: f.put({key = "ate", line = say.call("ate", long, ["frogs"], 77 + i), day = 77 + i, tex = Mats.tex("noise"), kept = 2 * int(i == 1)})
## The two goods with the longest riddles.
func _riddling() -> Array:
	var n := func(k: String) -> int: return maxi(Verses.DREAMS[k][0].length(), Verses.DREAMS[k][1].length())
	var l := Verses.DREAMS.keys(); l.sort_custom(func(x, y): return n.call(x) > n.call(y)); return l.slice(0, 2)
## Years as they go on, by the real rules' own state. The two riddles are the longest there are.
func _years(phase: String, who := "Dana", goods := ["glass", "gear"]) -> void:
	var y: Part = Net.sim.parts.years; y.phase = phase; y.who = who; y.goods = goods; y.time_left = 512.0; y.signs = []
	for k in goods: var l: Array = Verses.DREAMS[k]; y.signs.append(int(l[1].length() > l[0].length()))
	w.feature("years").state(y.state())
## `--shot dream`: the dream before your eyes, the market while it is only told, and in the lean years. `--only lean` takes just that.
func _dream() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; cam = p.cam; w.hud.visible = true; var f := w.feature("years"); var out := String(a.out).trim_suffix(".png"); var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + n + ".png"); print("SHOT dream", n)
	var drawn := func(n: int) -> void: RenderingServer.render_loop_enabled = true; for i in n: await get_tree().process_frame   # and not while anybody waits: needs --fixed-fps
	place(); RenderingServer.render_loop_enabled = false; _years("told"); w.on_message("dream", [f.goods, f.signs]); while f._t < 2.0: await get_tree().process_frame
	if not a.has("only"): await drawn.call(6); await snap.call("")
	RenderingServer.render_loop_enabled = false; f._dream = ""; f._hide(); Net.sim.storage.merge({glass = 380, gear = 412, plate = 640, refined = 210, canned = 96}, true)
	for q in ["told", "lean"]:
		if a.has("only") and not q in String(a.only).split(","): continue
		_years(q); w.st = Net.sim.views.slow_state(); w.hud.pages.market.tab = 0; w.hud.open("market"); w.hud.pages.market.tab = 0; w.hud.rebuild(); for i in 40: await get_tree().process_frame
		await drawn.call(4); await snap.call("_" + q); RenderingServer.render_loop_enabled = false; w.hud.close()
	get_tree().quit()
## `--shot chronicle`: a line read over the garden, then the window with days and pages that were really taken. `--shot leaf`: one page large, and the same page kept.
func _chronicle() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; cam = p.cam; w.hud.visible = true; var f := w.feature("chronicles"); var out := String(a.out).trim_suffix(".png"); var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + n + ".png"); print("SHOT ", a.shot, n)
	place(); for i in 6: await get_tree().process_frame
	if a.shot == "chronicle": f._tell(9, ["And it came to pass in the ninth day, that Dana removed the stream, and the fires went cold."], 0); while f._t < 1.0: await get_tree().process_frame
	if a.shot == "chronicle": await snap.call("_read"); f._lines.clear()
	var many := [["worm_slain", "And Dana slew the serpent, and spake of it at supper, and the day after also.", 9], ["raid_won", "And the men of the House of Hiddekel came one way, and fled seven ways.", 10], ["friend_sold", Verses.fill("And {who} knew not {other}, for there was silver in the matter.", {who = "Bartholomew the Meekest o…", other = "Bartholomew the Meekest o…"}), 77]]
	for q in many if a.shot == "chronicle" else many.slice(0, 1): w.on_message("page", q); w.on_message("page", q); place(); var n: int = f.pages.size(); for i in 90: if f.pages.size() == n: await get_tree().process_frame
	print("PAGES ", f.pages.size(), " waiting ", f._due.size()); if a.shot == "chronicle": tale("chronicles")
	w.hud.open("chronicles"); for i in 12: await get_tree().process_frame
	if a.shot == "leaf":
		if f.pages.is_empty(): print("ERROR no page"); get_tree().quit(1); return
		f.keep(f.pages[0]); for i in 90: if f.pages[0].kept == 1: await get_tree().process_frame
		f._large(f.pages[0])
	for i in 12: await get_tree().process_frame
	await snap.call(""); get_tree().quit()
## `--shot horns`: three friends, one of them the scapegoat, and the question that did it. From before and behind, as they fall, on the ground, and
## what whoever wears them sees.
func _horns() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; cam = p.cam; w.hud.visible = true; var s := Net.sim; var at := Vector2(0, 178); p.pos = w.terrain.at(at + Vector2(0, 30)); cam.fov = 40.0; var mid := w.terrain.at(at)
	for i in 3: var q := s.join(2 + i, ["Ilyra", "Tahn", "Ruth"][i]); q.pos = w.terrain.at(at + Vector2(i * 0.95 - 0.95, 0.25 * absf(i - 1.0))); q.yaw = PI + 0.25 * (1.0 - i); q.look = q.yaw; w.looks[q.peer] = Look.any(41 + i * 3)
	var goat: Scapegoat = s.parts.scapegoat; w.on_message("vote", ["goat", Data.GOAT.ask, ["Ilyra", "Tahn", "Ruth", "Nobody"], 30.0, true]); goat.goat = "Tahn"; goat.time_left = 3600.0; var begun := t
	for q in [["front", 1.0, 2.0], ["back", -1.0, 0.5], ["fall", -1.0, 0.0], ["down", -1.0, 1.5], ["sight", 1.0, 1.5]]:
		if a.has("only") and not q[0] in String(a.only).split(","): continue
		if q[0] == "fall": goat.goat = ""; while w.feature("scapegoat").who != "": await get_tree().process_frame
		if q[0] == "sight": goat.goat = w.my_stat()[1]; goat.time_left = 3600.0; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.yaw = 0.0; p.body_yaw = 0.0
		else: var eye := w.terrain.at(at + Vector2(0.35, 3.4 * q[1])); eye.y = mid.y + 1.75; cam.look_at_from_position(eye, mid + Vector3(0, 1.25 if q[0] != "down" else 0.75, 0))
		begun = t; while t - begun < q[2] + 0.4: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0]); print("SHOT horns ", q[0])
	get_tree().quit()
## The tree of the forbidden fruit: beside the first home, by night from afar, eaten through your own eyes (with --hud) and what came of it.
const FRUIT := {fruit = 0.33, fruit_night = 0.93, fruit_eat = 0.33, fruit_shame = 0.36}   ## name: clock
func _fruit() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; cam = p.cam; w.hud.visible = o_hud(); var f := w.feature("fruit"); var c: Vector2 = f.at; var d := -c.normalized(); var side := d.orthogonal(); var g := func(q: Vector2, up: float) -> Vector3: return w.terrain.at(q) + Vector3.UP * up
	p.pos = g.call(c + d * 6.0 + side * 0.8, 0.0); p.body_yaw = atan2(d.x, d.y); cam.fov = 60.0; var s := Net.sim; var hang: Vector3 = f._fruit.transform * f.HEART; var under := Vector2(hang.x, hang.z)
	match a.shot:
		"fruit": cam.look_at_from_position(g.call(c - d * 1.0 + side * 10.5, 1.8), g.call(c + d * 3.0, 3.4)); cam.fov = 74.0
		"fruit_night": p.pos = g.call(c - d * 90.0, 0.0); cam.look_at_from_position(g.call(c + d.rotated(TAU * 0.375) * 60.0, 3.0), g.call(c, 3.5)); cam.fov = 50.0
		"fruit_eat": p.pos = g.call(under + d * 2.1 + side * 0.2, 0.0); p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; var v := under - p.p2(); p.yaw = atan2(-v.x, -v.y); p.body_yaw = p.yaw; p.pitch = atan2(hang.y - p.pos.y - 1.65, v.length())
		"fruit_shame":
			var at := Vector2(0, 178); cam.fov = 40.0
			for i in 3: var q := s.join(2 + i, ["Ilyra", "Tahn", "Ruth"][i]); q.pos = g.call(at + Vector2(i * 0.95 - 0.95, 0.25 * absf(i - 1.0)), 0.0); q.yaw = PI + 0.25 * (1.0 - i); q.look = q.yaw; w.looks[q.peer] = Look.any(41 + i * 3)
			p.pos = g.call(at + Vector2(0, 30), 0.0); cam.look_at_from_position(g.call(at + Vector2(0.3, 3.6), 1.6), g.call(at, 0.95))
	RenderingServer.render_loop_enabled = false; var begun := t; while t - begun < 1.5: await get_tree().process_frame   # nobody sees how it comes to this
	if a.shot == "fruit_eat": f.use(p.target); while f.hold < Data.FRUIT.hold * 0.5 - 0.4: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true; for i in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out); print("SHOT ", a.shot); get_tree().quit()
## `--shot merchants`, `merchants_night`: their camp from in front, from behind, from afar, and what you are offered there with 20 of something in the pack.
const MERCHANTS := {merchants = 0.33, merchants_night = 0.93}   ## name: clock
func _merchants() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; cam = p.cam; cam.fov = 55.0; var s := Net.sim; var out := String(a.out).trim_suffix(".png"); var c: Vector2 = s.parts.caravan.at; print("merchants at %s, %.0f m from home" % [c, c.distance_to(s.home())])
	var d := (s.home() - c).normalized(); var side := d.orthogonal(); var g := func(q: Vector2, up: float) -> Vector3: return w.terrain.at(q) + Vector3.UP * up
	s.glut.refined = s.market.depth("refined"); s.players[1].pack = {refined = 25, plate = 30}; p.pos = g.call(c + d * 3.0 - side * 0.5, 0.0); p.body_yaw = atan2(d.x, d.y); RenderingServer.render_loop_enabled = false; var begun := t
	while t - begun < 1.5: await get_tree().process_frame
	for q in [["", d * 9.0 + side * 3.0, 2.3, 1.3, 50.0], ["_side", d * 3.5 - side * 7.5, 1.9, 1.0, 55.0], ["_back", -d * 8.0 + side * 5.0, 3.6, 1.0, 55.0], ["_far", d * 75.0 + side * 20.0, 6.0, 3.0, 40.0], ["_eyes", Vector2.ZERO, 0.0, 0.0, 70.0]]:
		if a.has("only") and not (String(q[0]).trim_prefix("_") if q[0] else "front") in String(a.only).split(","): continue
		w.hud.visible = o_hud() or q[0] in ["_eyes", "_far"]
		if q[0] == "_eyes": p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = g.call(c + d * 3.6 - side * 0.3, 0.0); p.yaw = atan2(d.x, d.y); p.body_yaw = p.yaw; p.pitch = -0.12
		else: cam.look_at_from_position(g.call(c + q[1], q[2]), g.call(c, q[3])); cam.fov = q[4]
		if q[0] == "_far": p.pos = g.call(c + q[1], 0.0)   # the mark over it is for whoever is far away
		RenderingServer.render_loop_enabled = true; for i in 10: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + q[0] + ".png"); print("SHOT %s%s  %s" % [a.shot, q[0], p.target.get("text", "")]); RenderingServer.render_loop_enabled = false
	get_tree().quit()
## `--shot belly`: swallowed with a friend, through your own eyes and with the real rules: across, the throat, a blow on the wall, the lamp above. `--shot bulge`: a serpent
## with somebody in it beside an empty one, from 40 and 60 m, the cough, the flight, and who comes out of it. `--who 3,8` dresses the two, `--only` takes just some pictures.
func _jonah() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var c := _flat(s); var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false); var who := String(a.get("who", "3,8")).split_floats(","); s.worm_cd = 1e9; s.raid_t = 1e9; s.threat = -1e9; s.gear = {}
	Settings.profile.look = Look.to_text(Look.any(int(who[0]))); w.ents.dress(w.my_id); var b := s.join(2, "Benjamin"); b.guise = Look.any(int(who[1])); w.looks[2] = b.guise; var o := s.join(3, "Ilyra"); o.guise = Look.any(5); w.looks[3] = o.guise; var line := []; var air := [Vector3.ZERO, false]
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001:
			RenderingServer.render_loop_enabled = t > e - 0.17; b.stamp = s.time; o.stamp = s.time; var dt := get_process_delta_time(); for q in line: q[1] += dt; q[0].pos = q[2] + Vector2(-sin(q[0].yaw), -cos(q[0].yaw)) * q[1] * 4.0; q[0].yaw = q[3]
			if air[1]: air[0].y -= Player.G * dt; b.pos += air[0] * dt; b.anim = Figures.TUMBLE; var g := w.terrain.height(b.pos.x, b.pos.z); if b.pos.y < g: b.pos.y = g; air[1] = false; b.anim = 0
			if a.shot == "bulge": for k in w.garden._f: if k.x > 3 and k.x < 7: for m in w.garden._f[k].nodes: m.visible = false
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void:
		if only and not n in only: return
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT jonah ", n)
	var worm := func(at: Vector2) -> Sim.Ent: var e := s.spawn("worm", at); e.state = "circle"; e.maxhp = 9e9; e.hp = 9e9; return e
	if a.shot == "belly":   # out of a real bite, as players see it: its body still comes up through where the room hangs
		p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(c); w.tv.update(p.pos, 0.0); o.pos = w.terrain.at(c + Vector2(70, 0)); b.pos = w.terrain.at(c + Vector2(1.5, 0.5)); await step.call(1.5); var e: Sim.Ent = worm.call(c); e.state = "emerge"
		var late := t + 4.0; while p.on == 0 and t < late: b.stamp = s.time; await get_tree().process_frame
		if p.on == 0: print("SHOT jonah: not swallowed"); get_tree().quit(1); return
		s.request(2, "gulped", [e.id]); b.anim = Figures.SIT; await step.call(0.2); await snap.call("open"); for i in 15: await step.call(1.0); await snap.call("s%02d" % (i + 1))
		for q in [["friend", 0.0, -0.05], ["throat", 0.42, 0.02], ["left", 1.3, 0.0], ["right", -1.2, 0.0], ["lamp", 0.1, 0.75], ["floor", 0.0, -0.8]]: var y: float = w.feature("jonah").seat(p.on, p.seat).basis.get_euler().y + q[1]; p.yaw = y; p.body_yaw = y; p.pitch = q[2]; await step.call(0.4); await snap.call(q[0])
		p.yaw = w.feature("jonah").seat(p.on, p.seat).basis.get_euler().y; p.pitch = -0.05; w.feature("jonah").press(); await step.call(0.2); await snap.call("blow"); await step.call(0.6)
		w.feature("jonah")._throw(p.on); b.anim = Figures.POUND; await step.call(0.13); await snap.call("friend_blow"); b.anim = Figures.SIT; await step.call(0.8); s.parts.jonah.out(e.id, "wound"); await step.call(0.12); await snap.call("cough"); await step.call(0.5); await snap.call("flight"); get_tree().quit(); return
	var low := INF   # the flattest wide field, without trees: both of them have to be seen from end to end
	for i in 6000:
		var q := Vector2.from_angle(i * 2.4) * (150.0 + i * 0.2); var u := INF; var v := -INF
		@warning_ignore("integer_division")
		for k in 30: var h := w.terrain.height(q.x - 40.0 + 30.0 * (k % 6), q.y - 20.0 + 22.0 * (k / 6)); u = minf(u, h); v = maxf(v, h)
		if v - u < low and u > 3.0: low = v - u; c = q
	var yaw := PI * 0.5; var full: Sim.Ent = worm.call(c + Vector2(20, 14)); var free: Sim.Ent = worm.call(c + Vector2(20, -16)); full.yaw = yaw; free.yaw = yaw; line = [[full, 0.0, full.pos, yaw], [free, 0.0, free.pos, yaw]]
	p.pos = w.terrain.at(c + Vector2(0, 60)); s.players[1].pos = p.pos; w.hud.visible = o_hud(); p.camera_owned = false; p.view.first_person = false; w.tv.update(p.pos, 0.0); o.pos = w.terrain.at(c + Vector2(60, 40)); b.pos = w.terrain.at(c + Vector2(18, 14)); await step.call(0.5)
	s.parts.jonah._takes(b, full, 0.0); s.request(2, "gulped", [full.id]); b.anim = Figures.SIT; var see := func(far: float, lens: float) -> void: var m := Vector2(full.pos.x + 42.0, c.y); var q := w.terrain.at(m + Vector2(0, 0.8) * far); cam.fov = lens; cam.look_at_from_position(q + Vector3.UP * far * 0.6, w.terrain.at(m) + Vector3.UP * 2.0)
	await step.call(6.0); see.call(40.0, 60.0); await step.call(0.1); await snap.call("40"); see.call(60.0, 60.0); await step.call(0.1); await snap.call("60"); see.call(60.0, 75.0); w.feature("jonah")._throw(full.id); await step.call(0.12); await snap.call("writhe"); await step.call(0.5)
	see.call(45.0, 75.0); s.parts.jonah.out(full.id, "horn"); air[0] = Vector3(-sin(yaw), 0, -cos(yaw)) * sqrt(Data.JONAH.cough * Data.JONAH.cough - 6.9 * 6.9) + Vector3.UP * 6.9; air[1] = true
	for i in 5: await step.call(0.1 if i == 0 else 0.2); await snap.call("cough_%d" % i)
	while air[1]: await step.call(0.1)
	line = []; await step.call(0.8)
	for q in [["front", 0.0], ["back", PI]]: cam.fov = 40.0; var d := Vector3(-sin(b.yaw + q[1]), 0, -cos(b.yaw + q[1])); cam.look_at_from_position(b.pos + d * 3.6 + Vector3.UP * 1.6, b.pos + Vector3.UP * 0.95); await step.call(0.5); await snap.call("slime_" + q[0])
	get_tree().quit()
## The flood. `--sec` and `--storeys` for another moment of it, `--only far,swim` for some of its pictures. The first one has no name of its own.
const FLOOD := {flood_rain = [300.0, 1], flood_half = [1000.0, 3], flood_hold = [1100.0, 3], flood_dove = [1100.0, 3], flood_land = [1100.0, 3], flood_page = [300.0, 1]}   ## seconds of rain, storeys that stand
func _flood() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var f: Flood = s.parts.flood; var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false); p.camera_owned = false; p.control = false; p.view.first_person = false; w.hud.visible = o_hud()
	var friends: Array = [2, 3, 4, 5].map(func(i): return s.players[i]); for q in friends: w.looks[q.peer] = q.guise
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001: RenderingServer.render_loop_enabled = t > e - 0.17; (func(): for q in friends: q.stamp = s.time).call(); await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void:
		if only and not (n if n else "main") in only: return
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + ("_" + n if n else "") + ".png"); print("SHOT flood ", n)
	var see := func(n: String, eye: Vector3, at: Vector3, lens := 60.0) -> void:
		if only and not (n if n else "main") in only: return
		cam.fov = lens; cam.look_at_from_position(eye, at); await step.call(0.4); await snap.call(n)
	var side := Vector2.from_angle(-f.yaw); var long := side.orthogonal(); var on := func(q: Vector2, up: float) -> Vector3: var h := maxf(w.terrain.height(q.x, q.y), w.fac.water); return Vector3(q.x, h + up, q.y)
	for i in friends.size(): friends[i].pos = on.call(f.at + side * 10.0 + long * (i * 3.0 - 4.0), 0.0)
	p.pos = on.call(f.at + side * 16.0, 0.0); await step.call(1.5)
	RenderingServer.render_loop_enabled = false; while not w.figs.dressed(): await get_tree().process_frame; for q in friends: q.stamp = s.time   # or somebody changes clothes between two pictures
	RenderingServer.render_loop_enabled = true; await step.call(0.2)
	match a.shot:
		"flood_rain", "flood_half":
			var home := s.home(); var shore := _shore_of(home)
			for i in friends.size(): friends[i].pos = on.call(home + Vector2(6 + i * 2.5, 9 + i * 3), 0.0); friends[i].yaw = i * 1.1
			if a.shot == "flood_half": for i in friends.size(): friends[i].pos.y = w.fac.water - Data.FLOOD.eyes; friends[i].anim = Figures.SWIM
			await step.call(1.0)
			await see.call("", on.call(home + Vector2(16, 26), 3.2), on.call(home + Vector2(-4, -6), 1.5))
			var out_ := _off_shore(shore); await see.call("bank", on.call(shore + out_ * 9.0 + out_.orthogonal() * 5.0, 2.6), on.call(shore - out_ * 5.0, 0.3))
			await see.call("above", on.call(shore, 26.0), on.call(shore + (shore - home).normalized() * 10.0, 0.0))
			await see.call("far", on.call(home + Vector2(30, 80), 14.0), on.call(home, 2.0))
			await see.call("ark", on.call(f.at - side * 33.0 + long * 20.0, 6.0), on.call(f.at, 4.0))
			await see.call("ramp", on.call(f.at + side * 21.0 - long * 3.0, 3.0), on.call(f.at + long * 4.0, 4.0))
			for i in friends.size(): friends[i].pos = on.call(f.at + side * 11.0 - long * (i * 2.6 - 1.0), -Data.FLOOD.eyes if a.shot == "flood_half" else 0.0); friends[i].yaw = f.yaw + 0.3 * i
			await see.call("swim", friends[1].pos + Vector3(4.5, 2.6, 5.5), friends[1].pos + Vector3(0, 1.0, 0), 50.0)
			await see.call("bow", on.call(f.at + long * 46.0 - side * 9.0, 4.0), on.call(f.at, 5.0))
			for q in friends: s.request(q.peer, "ark_in", [])
			s.request(1, "ark_in", []); p.camera_owned = true; await step.call(1.0); var x: Transform3D = w.feature("flood").ship.transform; await snap.call("seat"); p.camera_owned = false
			await see.call("aboard", x * Vector3(5.5, 11.5, -24.0), x * Vector3(0, 4.0, -12.0), 55.0)
		"flood_hold", "flood_dove", "flood_land":
			s.parts.beasts.given = {lamb = ["Fluff", "Dana", 1], dove = ["Noa", "Dana", 1], ass = ["Balaam", "Ilyra", 1]}
			for q in friends: s.request(q.peer, "ark_in", [])
			for q in [["beasts", "lamb"], ["flood", "silo"], ["flood", "plate"], ["beasts", "ass"], ["flood", "lampstand"], ["multitude", "%s" % s.parts.multitude.cargo()[0].id if s.parts.multitude.cargo() else ""], ["flood", "labour"], ["flood", "blade2"], ["tablets", "1"], ["flood", "gear"], ["beasts", "dove"]]: s.request(2, "ark_load", q)
			s.request(1, "ark_in", []); p.camera_owned = true; await step.call(0.5); f.t = Data.FLOOD.time; await step.call(0.8); await snap.call("close"); await step.call(4.2); var h: Hold = w.feature("flood").hold
			if a.shot == "flood_hold":
				await snap.call(""); p.yaw += 0.9; await step.call(0.5); await snap.call("left"); p.yaw -= 1.9; await step.call(0.5); await snap.call("right"); p.yaw += PI + 1.0; await step.call(0.5); await snap.call("back"); p.camera_owned = false
				await see.call("all", h.transform * Vector3(0.0, 3.6, 7.0), h.transform * Vector3(0, 1.0, -3.0), 72.0)
				for i in 8: var q: Transform3D = h.transform * (h._stalls[i] as Transform3D); await see.call("stall%d" % (i + 1), q * Vector3(0, 1.4, -2.7), q * Vector3(0, 0.7, 0), 55.0)
				h.stow([["gift", "", "", "", "", "wisdom"], ["pilgrim", "", "", "", "", "4"], ["tablet", "", "", "", "", "1"], ["psalm", "", "", "", "", "labour"], ["building", "", "", "", "", "lampstand"], ["building", "", "", "", "", "belt2"]])
				for i in 6: var q: Transform3D = h.transform * (h._stalls[i] as Transform3D); await see.call("more%d" % (i + 1), q * Vector3(0, 1.4, -2.7), q * Vector3(0, 0.7, 0), 55.0)
			else:
				p.yaw = h.first_look(p.seat); p.pitch = 0.0; w.hud.visible = true; f._go(Flood.LIGHT); w.feature("flood").state(f.state())
				for q in [[2.6, "line"], [5.4, "in"], [5.8, "near"], [6.3, ""], [12.0, "vote"]]: await step.call(q[0] - w.feature("flood").t); await snap.call(q[1])
				if a.shot == "flood_land": f.chosen = "giants"; f._go(Flood.LAND); w.feature("flood").state(f.state()); for q in [[0.5, "up"], [0.8, "door"], [1.3, "open"], [1.9, "light"], [2.6, "white"]]: await step.call(q[0] - w.feature("flood").t); await snap.call(q[1])
		"flood_page":
			for q in [["flood", "silo"], ["flood", "plate"], ["flood", "labour"]]: s.request(2, "ark_load", q)
			s.request(1, "ark_in", []); for q in [2, 3]: s.request(q, "ark_in", [])
			s.request(2, "ark_ready", [true]); await step.call(1.0); w.hud.visible = true; w.hud.open("flood"); await step.call(1.5); await snap.call(""); w.feature("flood").page_.group = "item"; w.hud.rebuild(); await step.call(0.6); await snap.call("goods")
	get_tree().quit()
## The dry place nearest to home from which one sees the water.
func _shore_of(home: Vector2) -> Vector2:
	for i in 40000: var q := home + Vector2.from_angle(i * 2.4) * sqrt(i) * 1.5; var y := w.terrain.height(q.x, q.y); if y > w.fac.water + 0.2 and y < w.fac.water + 0.9: return q
	return home
## The way the water lies from there.
func _off_shore(q: Vector2) -> Vector2:
	var r := Vector2.ZERO; for i in 16: var o := Vector2.from_angle(i * TAU / 16.0); r += o * (w.terrain.height(q.x, q.y) - w.terrain.height(q.x + o.x * 8.0, q.y + o.y * 8.0))
	return r.normalized()
## `--shot linen`: a fallen friend on the grass, on your shoulder, called forth beside a bed, in linen from all sides, and yourself as a body from above. `--who 3,8`, `--only`.
func _linen() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var c := _flat(s); var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false); var who := String(a.get("who", "3,8")).split_floats(","); s.worm_cd = 1e9; s.raid_t = 1e9; var me: Sim.P = s.players[w.my_id]
	Settings.profile.look = Look.to_text(Look.any(int(who[0]))); w.ents.dress(w.my_id); var b := s.join(2, "Benjamin"); b.guise = Look.any(int(who[1])); w.looks[2] = b.guise
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001: RenderingServer.render_loop_enabled = t > e - 0.17; b.stamp = s.time; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void:
		if only and not n in only: return
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT linen ", n)
	var view := func(from: Vector3, to: Vector3, lens := 40.0) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = lens; cam.look_at_from_position(from, to)
	var bed := Factory.tile(w.terrain.at(c)) + Vector2i(1, -1); s.fac.add("bed", bed, 0)
	for q: Factory.B in s.fac.all.values(): if q.type == "bed" and not w.fac.all.has(q.id): w.placed([q.id, q.type, q.pos, q.rot, q.hp, "", ""], false)
	p.control = true; p.pos = w.terrain.at(c + Vector2(-14, 0)); p.yaw = -PI * 0.5; p.body_yaw = p.yaw; p.pitch = -0.75; p.weapon = 0; b.pos = w.terrain.at(c + Vector2(-12.4, 0.2)); b.yaw = 0.6; b.pack = {plate = 8}; w.tv.update(p.pos, 0.0); await step.call(1.0); s.harm.kill_player(b); w.hud.visible = false; view.call(b.pos + Vector3(1.6, 3.0, 2.6), b.pos); await step.call(3.5); await snap.call("body")
	w.hud.visible = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; await step.call(0.8); await snap.call("aim"); _key(KEY_ALT, true); await step.call(4.0); await snap.call("raise"); _key(KEY_ALT, false); await step.call(0.3)
	p.deeds.command("use"); _key(KEY_W, true); await step.call(1.0); w.hud.visible = false; view.call(p.pos + Vector3(0.5, 2.4, 4.0), p.pos + Vector3.UP * 0.9); await step.call(0.03); await snap.call("bear"); _key(KEY_W, false)
	p.pos = w.terrain.at(c + Vector2(0, 0.5)); await step.call(0.4); _key(KEY_ALT, true); await step.call(1.0); w.hud.visible = true; view.call(p.pos + Vector3(-2.2, 1.5, 3.6), p.pos + Vector3(0.6, 0.7, 0), 45.0); await step.call(0.1); await snap.call("kneel"); p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0
	var late := t + 4.0; while b.dead > 0.0 and t < late: await step.call(0.05)
	_key(KEY_ALT, false); b.anim = Figures.KNEEL; w.hud.visible = false; view.call(b.pos + Vector3(2.4, 1.5, 3.4), b.pos + Vector3.UP * 0.8); await step.call(0.4); await snap.call("rise"); b.anim = 0; b.pos = w.terrain.at(c + Vector2(-5, 5)); b.yaw = 0.0; b.look = 0.0; p.pos = w.terrain.at(c + Vector2(-5, -9)); await step.call(1.2)
	for q in [["front", 0.35, 3.2, 40.0], ["back", PI + 0.35, 3.2, 40.0], ["head", 0.3, 1.5, 34.0], ["far_front", 0.0, 10.0, 60.0], ["far_back", PI, 10.0, 60.0]]:
		var d: Vector3 = Vector3(-sin(q[1]), 0.0, -cos(q[1])) * q[2]; var up: float = 1.62 if q[0] == "head" else 0.95; view.call(b.pos + d + Vector3.UP * (up + 0.35), b.pos + Vector3.UP * up, q[3]); await step.call(0.4); await snap.call(q[0])
	p.pos = w.terrain.at(c + Vector2(-9, 0)); p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.yaw = 0.4; b.pos = w.terrain.at(c + Vector2(-9, 6)); w.hud.visible = true; await step.call(0.5); s.harm.kill_player(me); await step.call(2.6); await snap.call("own"); p.deeds.command("use"); await step.call(0.3); await snap.call("woke"); get_tree().quit()
## `--shot sold`: somebody on your shoulder, in the air, in a stream, and you on theirs, all through the real rules. `--who 3,8` dresses the two,
## `--only carry,throw,bar,float,burrow` takes just those.
## `--shot flows`: streams with a side that is first from above and near, and what is said of the one you look at.
func _flows() -> void:
	var p := w.player; cam = p.cam; w.hud.visible = false; p.control = false; var c := (_flat(Net.sim) / Data.TILE).floor() * Data.TILE + Vector2.ONE; var only := String(a.get("only", "")).split(",", false); var at := func(x: float, y: float, up: float) -> Vector3: return w.terrain.at(c + Vector2(x, y)) + Vector3.UP * up
	p.pos = at.call(-8.0, 5.0, 0.0); get_viewport().disable_3d = true; while t < float(a.get("after", 12.0)): await get_tree().process_frame
	for q: Array in [["over", at.call(-2.0, 13.0, 9.0), at.call(-2.0, 0.0, 0.0)], ["near", at.call(-3.0, 4.5, 2.6), at.call(-3.5, -1.0, 0.3)], ["look", at.call(-5.0, 3.0, 0.0), at.call(-5.0, 0.0, 0.3)]]:
		if only.size() and not q[0] in only: continue
		var eyes: bool = q[0] == "look"; p.camera_owned = eyes; p.view.first_person = eyes; p.control = eyes; w.hud.visible = eyes; cam.fov = 45
		if eyes:
			p.pos = q[1]; p.vel = Vector3.ZERO; p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.5; var t0 := t
			while t - t0 < 2.5: await get_tree().process_frame
		else: cam.look_at_from_position(q[1], q[2])
		get_viewport().disable_3d = false; for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0]); print("SHOT %s %s" % [q[0], p.target.get("text", "")])
	get_tree().quit()
## `--shot reach`: the ring of whatever has a reach, in the hand and where it stands. Name -> [what is in the hand, the tile looked at, the eye from there, "" or the building looked at]. --only eye,balm
const REACH_FARM := Vector2i(-50, -20)
const REACHES := {eye = ["turret", Vector2i(34, 6), Vector3(-16, 20, 30)], low = ["turret", Vector2i(34, 6), Vector3(0, 2.2, 10)], balm = ["repair", Vector2i(16, 11), Vector3(4, 34, 34)], grove = ["grove", Vector2i(6, 10), Vector3(4, 34, 34)], hive = ["hive", Vector2i(-46, -8), Vector3(4, 26, 26)],
	potter = ["", Vector2i(17, 25), Vector3(0, 1.7, 7.0)], stands = ["", Vector2i(42, 1), Vector3(-1.0, 1.7, 4.5)], bow = ["harpoon", Vector2i(30, 10), Vector3(0, 55, 45)]}
func _reach() -> void:
	var p := w.player; cam = p.cam; cam.fov = 60; w.hud.visible = o_hud(); var only := String(a.get("only", "")).split(",", false); p.camera_owned = false; p.control = true; var wait := func(sec: float) -> void: var e := t + sec; while t < e: RenderingServer.render_loop_enabled = t > e - 0.35; await get_tree().process_frame
	get_viewport().disable_3d = true; p.pos = w.terrain.at(Vector2(20, 60)); await wait.call(float(a.get("after", 6.0)))
	for k: String in REACHES:
		if only.size() and not k in only: continue
		var q: Array = REACHES[k]; var c := w.terrain.at((Vector2(q[1]) + Vector2.ONE * 0.5) * Data.TILE); p.builder.set_build(""); p.pos = w.terrain.at(Vector2(c.x, c.z) + Vector2(q[2].x, q[2].z).limit_length(20.0)); p.builder.set_build(q[0])
		get_viewport().disable_3d = false; var till := t + 2.5; while t < till: cam.look_at_from_position(c + q[2], c + Vector3.UP * (0.0 if q[0] else 1.0)); RenderingServer.render_loop_enabled = t > till - 0.35; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % k); print("SHOT %s %s %s" % [k, p.builder.why, p.target.get("text", "")]); get_viewport().disable_3d = true
	get_tree().quit()
## `--shot dive`: a stream is drawn across two others and a machine, not let go of yet. `--row 60` draws it elsewhere
func _dive() -> void:
	var p := w.player; cam = p.cam; cam.fov = 58; w.hud.visible = o_hud(); p.camera_owned = false; p.control = true; var y := int(a.get("row", 36)); var at := func(x: int) -> Vector3: return w.terrain.at((Vector2(x, y) + Vector2.ONE * 0.5) * Data.TILE)
	get_viewport().disable_3d = true; while t < float(a.get("after", 4.0)): await get_tree().process_frame
	p.pos = at.call(19) + Vector3(0, 0, 12); p.builder.set_build("belt2"); var from: Vector3 = at.call(27) + Vector3(-19, 15, 15); var step := func(x: int, n: int) -> void: for i in n: cam.look_at_from_position(from, at.call(x)); await get_tree().process_frame
	await step.call(10, 4); p.deeds.press(); await step.call(27, 4); get_viewport().disable_3d = false; await step.call(27, 12)
	p.builder.cursor = at.call(27); await RenderingServer.frame_post_draw; print("SHOT dive %s %s %s" % [p.builder.path, p.builder.under, p.builder.why]); get_viewport().get_texture().get_image().save_png(String(a.out)); get_tree().quit()
## `--shot readout`: the card about each machine of a small base as one looks at it, then with too little power, then by the pointer from above.
func _readout() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var c := Vector2i((_flat(s) / Data.TILE).floor()); var only := String(a.get("only", "")).split(",", false); w.hud.visible = true
	var mid := func(k: String) -> Vector2: var tile: Vector2i = c + Stage.READOUT[k][1]; return (Vector2(tile) + Vector2.ONE * (Data.BUILDINGS[Stage.READOUT[k][0]].size * 0.5)) * Data.TILE
	var wait := func(sec: float) -> void:   # nobody looks until the last moment
		var e := t + sec; while t < e: RenderingServer.render_loop_enabled = t > e - 0.35; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % n); print("SHOT %s %s" % [n, p.target.get("text", "")])
	p.pos = w.terrain.at((Vector2(c) + Vector2(0, 16)) * Data.TILE); get_viewport().disable_3d = true; await wait.call(float(a.get("after", 20.0)))
	for k: String in ["smelter", "hall", "pump", "chest", "bush", "eye", "short", "above"]:
		if only.size() and not k in only: continue
		var at: String = "smelter" if k in ["short", "above"] else k
		if k == "short":
			var bush := s.fac.at(c + Stage.READOUT.bush[1]); bush.inv = {}; s.fac.nat.set_mstate(bush.id, PackedFloat32Array([0, 0, 0, 0, 0])); for i in 14: Stage.put(s, "harpoon", c + Vector2i(-10 + i * 2, -10))
		var m: Vector2 = mid.call(at); var half: float = Data.BUILDINGS[Stage.READOUT[at][0]].size * Data.TILE * 0.5
		p.camera_owned = true; p.view.first_person = true; p.control = true; p.pos = w.terrain.at(m + Vector2(0, half + 3.0)); p.vel = Vector3.ZERO; p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.3 if half > 1.5 else -0.45
		if k == "above": p.overview = true; p.pitch = -1.0
		get_viewport().disable_3d = false; await wait.call(2.5)
		if k == "above": get_viewport().warp_mouse(p.cam.unproject_position(w.terrain.at(m) + Vector3.UP)); await wait.call(1.5)   # the pointer on the machine
		await snap.call(k); get_viewport().disable_3d = true
	get_tree().quit()
func _sold() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; var c := _flat(s); var who := String(a.get("who", "3,8")).split_floats(","); var only := String(a.get("only", "")).split(",", false)
	var b := s.join(2, "Benjamin"); b.guise = Look.any(int(who[1])); Settings.profile.look = Look.to_text(Look.any(int(who[0]))); w.looks[2] = b.guise; w.ents.dress(w.my_id); var f: Feature = w.feature("carry")
	var want := func(n: String) -> bool: return only.is_empty() or n in only
	var wait := func(sec: float) -> void:   # nobody looks until the last moment
		var e := t + sec; while t < e: RenderingServer.render_loop_enabled = t > e - 0.35; b.stamp = s.time; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % n); print("SHOT sold ", n)
	var view := func(from: Vector3, to: Vector3, lens := 40.0) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = lens; cam.look_at_from_position(from, to)
	var eyes := func(on: bool, pitch: float) -> void: p.camera_owned = on; p.view.first_person = on; p.pitch = pitch
	var meet := func(at: Vector2, yaw: float) -> void:
		s.seats.let_go(b); s.seats.let_go(s.players[w.my_id]); p.unbind(); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); f.rest.clear(); s.parts.carry.chain.clear(); f.chain.clear(); p.pos = w.terrain.at(at); p.vel = Vector3.ZERO; p.yaw = yaw; p.body_yaw = yaw; b.pos = w.terrain.at(at + Vector2(-sin(yaw), -cos(yaw)) * 1.4); b.yaw = yaw; b.anim = 0; w.tv.update(p.pos, 0.0); await wait.call(0.8)
	p.control = true; await wait.call(2.0)
	if want.call("carry") or want.call("throw"):
		await meet.call(c + Vector2(-6, -8), -PI * 0.5); w.ents.dress(2); w.hud.visible = true; eyes.call(true, -0.1); await wait.call(0.6); await snap.call("offer"); w.hud.visible = false; p.camera_owned = false; p.view.first_person = false; f.take_up(2, "lift", Data.CARRY.pace); _key(KEY_W, true); await wait.call(0.9)
		for q in [["side", 0.0], ["front", 2.3], ["back", -2.0]]:
			var d := Vector3(sin(q[1]), 0.12, cos(q[1])) * 4.2; view.call(p.pos + d + Vector3.UP, p.pos + Vector3.UP * 1.05); await get_tree().process_frame; view.call(p.pos + d + Vector3.UP, p.pos + Vector3.UP * 1.05); await snap.call("carry_" + q[0])
		eyes.call(true, -0.08); await wait.call(0.4); await snap.call("carry_eyes"); p.pitch = -0.7; await wait.call(0.3); await snap.call("carry_down"); eyes.call(false, -0.1); w.hud.visible = true; p.camera_owned = true; await wait.call(0.4); await snap.call("carry_play"); w.hud.visible = false; _key(KEY_W, false); await wait.call(0.3)
		var from := p.pos; view.call(from + Vector3(2.5, 1.8, 7.5), from + Vector3(2.5, 1.4, 0), 50.0); f._throw(2); for i in 4: await wait.call(0.2); await snap.call("throw_%d" % i)
	if want.call("bar"):
		await meet.call(c + Vector2(-6, 8), -PI * 0.5); s.request(2, "lift", [w.my_id]); b.anim = Figures.CARRY; w.hud.visible = true; await wait.call(0.6); for i in 3: p.deeds.command("jump"); await wait.call(0.1)
		eyes.call(true, -0.15); p.view.first_person = false; p.view.dist = 4.4; await wait.call(0.6); await snap.call("bar"); eyes.call(true, 0.0); await wait.call(0.4); await snap.call("bar_eyes"); w.hud.visible = false; view.call(p.pos + Vector3(2.0, 0.6, 3.4), p.pos + Vector3.DOWN * 0.4); await get_tree().process_frame; await snap.call("bar_side"); s.seats.let_go(s.players[w.my_id])
	if want.call("float"):
		await meet.call(c + Vector2(1, 4), 0.0); p.camera_owned = false; p.view.first_person = false; var bend := w.terrain.at((c / Data.TILE).floor() * Data.TILE + Vector2(15, 1)); var o := bend - Vector3(9, 0, 0)
		p.pos = w.terrain.at(Vector2(o.x, o.z)) + Vector3.UP * 0.4; p.yaw = -PI * 0.5; f._into(true); view.call(bend + Vector3(-1.5, 5.0, 4.5), bend, 45.0)
		for i in 6: await wait.call(0.5 if i else 1.2); await snap.call("float_%d" % i)
		p.pos = w.terrain.at(Vector2(o.x, o.z)) + Vector3.UP * 0.4; f.drift = null; p.unbind(); f._into(true); view.call(o + Vector3(3.5, 0.9, 3.0), o + Vector3(3.5, 0.3, 0)); await wait.call(0.9); await snap.call("float_low"); eyes.call(true, -0.1); w.hud.visible = true; await wait.call(0.7); await snap.call("float_eyes"); eyes.call(false, -0.3); p.camera_owned = true; await wait.call(0.6); await snap.call("float_play")
	if want.call("burrow"):   # in and out, by the two views of whoever floats and by the eyes of somebody beside it
		var line := (c / Data.TILE).floor() + Vector2(0, -4); var mid := func(x: float) -> Vector3: return w.terrain.at((line + Vector2(x, 0.5)) * Data.TILE)
		await meet.call(c + Vector2(0, 3), 0.0)
		for q in ["own", "back", "other"]:
			for end in ["in", "out"]:
				var at: Vector3 = mid.call(-5.6 if end == "in" else -2.4); var stop: Vector3 = mid.call(-0.5 if end == "in" else 4.5); f.drift = null; p.unbind(); s.seats.let_go(b); var way: Drift = null; var n := 0
				if q == "other": p.pos = mid.call(-0.5 if end == "in" else 4.5) + Vector3(0, 0, 4.5); eyes.call(true, -0.3); p.yaw = 0.0; b.pos = at; b.anim = Figures.FLOAT; b.yaw = -PI * 0.5; await wait.call(1.0); way = Drift.start(w.fac, Vector2(at.x, at.z))
				else: b.pos = w.terrain.at(c + Vector2(-12, 9)); p.pos = at + Vector3.UP * 0.4; p.yaw = -PI * 0.5; eyes.call(q == "own", -0.15); p.camera_owned = true; await wait.call(0.6); f._into(true)
				while n < 9:
					var x: float = way.at.x if way else p.pos.x; var near := x > stop.x - 2.2; RenderingServer.render_loop_enabled = near; b.stamp = s.time; await get_tree().process_frame
					if way: way.step(1.0 / 30.0, Vector2.RIGHT); var g := w.terrain.height(way.at.x, way.at.y); b.pos = Vector3(way.at.x, lerpf(b.pos.y, g - 2.5 if way.under else g + 0.3, 1.0 - exp(-20.0 / 30.0)), way.at.y); b.anim = Figures.FLOAT
					if near and Engine.get_process_frames() % 3 == 0: await snap.call("%s_%s_%d" % [q, end, n]); n += 1
				RenderingServer.render_loop_enabled = true
	get_tree().quit()
## `--shot along`: everything that takes friends along, with every place taken, `--shot along_worm` only that one.
const ALONG := {thopter = [Vector3(-5, 2.2, -6), Vector3(0, 1.3, 0)], eagle = [Vector3(-7, 4.0, -8), Vector3(0, 1.8, 0)], harvester = [Vector3(-8, 7, 6), Vector3(0, 5.2, 0.6)], airlifter = [Vector3(-7, 9, 15), Vector3(0, 6, 8)], leviathan = [Vector3(-9, 21, 17), Vector3(0, 15, 3)], worm = [Vector3(-13, 17, 12), Vector3(0, 6, 28)]}
func _along() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; var c := _flat(s); var only := String(a.shot).trim_prefix("along").trim_prefix("_"); p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; await _friends(1.0); var look := ALONG.duplicate(); var u := String(a.get("eye", "")).split_floats(","); if only and u.size() == 6: look[only] = [Vector3(u[0], u[1], u[2]), Vector3(u[3], u[4], u[5])]
	for n: String in ALONG:
		if only and n != only: continue
		var e := Stage.riders(s, n, c); var by: Sim.P = s.players[2]; for q: Sim.P in s.players.values(): w.looks[q.peer] = q.guise
		p.pos = w.terrain.at(c + Vector2(look[n][0].x, look[n][0].z) * 3.0); await _friends(0.3); var till := t + 3.0
		while t < till:   # a serpent has to crawl before it lies in a row
			if n == "worm": e.pos.y -= 9.0 * get_process_delta_time(); by.steer = Vector3(e.pos.x, 0, e.pos.y); by.steer_yaw = 0.0
			await _friends(0.0, t > till - 0.35)
			var o := Vector3(e.pos.x, w.ents.view[e.id].node.position.y if w.ents.view.has(e.id) and n != "worm" else w.terrain.height(e.pos.x, e.pos.y), e.pos.y); cam.fov = 50.0; cam.look_at_from_position(o + look[n][0], o + look[n][1])
		print("SHOT along ", n, " they do ", range(3, 3 + Village.seats(e)).map(func(i): return w.ents.people[i].act), " of ", EntView.POSES.get(w.ents.view[e.id].kind, 0))
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out if only else String(a.out).trim_suffix(".png") + "_%s.png" % n)
	get_tree().quit()
## `--shot dove` and `eagle`, `--as park`, glide, beat, stoop or land, somebody on it, and on the eagle a friend behind. `--shot seize`: a raider in its claws, `--as friend` a friend. `--at 1.3` seconds until the picture, `--eye x,y,z,x,y,z` from the bird.
const BIRDS := {dove = [Vector3(-5.5, 1.8, -6.5), Vector3(0, 1.0, 0)], eagle = [Vector3(-9, 3.0, -10.5), Vector3(0, 1.6, 0)], seize = [Vector3(-8, -1.5, -8.5), Vector3(0, 0.6, 0)]}
func _birds() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; await _friends(1.0); var how: String = a.get("as", "glide"); var kind := "dove" if a.shot == "dove" else "eagle"; var c := _flat(s) + Vector2(0, 60)
	var e := Stage.riders(s, kind, c); var by: Sim.P = s.players[2]; for q: Sim.P in s.players.values(): w.looks[q.peer] = q.guise
	var d: Dictionary = Data.BIRDS[kind]; var v: Vector2 = {park = Vector2.ZERO, beat = Vector2(d.glide * 0.6, d.climb), stoop = Vector2(d.stoop * 0.6, -d.stoop * 0.6), land = Vector2(6.0, -2.5)}.get(how, Vector2(d.glide, -d.sink)); var long := float(a.get("at", "2.0" if a.shot == "seize" else "1.0")); var g := s.terrain.height(c.x, c.y)
	e.y = g if how == "park" else g + maxf(2.0, 16.0 - v.y * long) if how != "land" else g + 2.0 - v.y * long; var look: Array = BIRDS[a.shot]; var u := String(a.get("eye", "")).split_floats(","); if u.size() == 6: look = [Vector3(u[0], u[1], u[2]), Vector3(u[3], u[4], u[5])]
	p.pos = w.terrain.at(c + Vector2(40, 0)); var who := 0
	if a.shot == "seize":
		if how == "friend": who = -5; s.players[5].pos = Vector3(e.pos.x, e.y - 3.0, e.pos.y); s.players[5].on = 0
		else: var x := s.spawn("enemy", e.pos, String(a.get("sub", "raider"))); x.maxhp = 60.0; x.hp = 60.0; who = x.id
	await _friends(0.0)   # until they are dressed, however long that takes
	var x_: Dictionary = w.ents.view.get(e.id, {}); if x_: x_.spd = v.x; x_.sv = v.x; x_.climb = v.y   # it has been at it for a while
	var till := t + long; var asked := false
	while t < till:
		var dt := get_process_delta_time(); e.pos.y -= v.x * dt; e.y = maxf(e.y + v.y * dt, s.terrain.height(e.pos.x, e.pos.y)); by.steer = Vector3(e.pos.x, e.y, e.pos.y); by.steer_yaw = 0.0
		if who and not asked:   # wherever they went while everybody was dressed, for a moment the bird is right over them
			asked = true; var y := e.y; var x: Sim.Ent = s.ents.get(who); if x: x.pos = e.pos; x.state = "walk"
			else: s.players[5].pos = s.terrain.at(e.pos); s.players[5].on = 0
			e.y = s.terrain.height(e.pos.x, e.pos.y) + 3.0; s.request(2, "seize", [who]); e.y = y; print("SHOT claws ", s.parts.wings.state())
		await _friends(0.0, t > till - 0.2); if not w.ents.view.has(e.id): continue
		var o: Vector3 = w.ents.view[e.id].node.position; cam.fov = 50.0; cam.look_at_from_position(o + look[0], o + look[1])
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out); print("SHOT ", a.shot, " ", how); get_tree().quit()
## Lets time pass, at least one frame, and until they are dressed. The machines of the friends are not here, so what they say they say now. Drawn only at the end.
func _friends(sec: float, seen := false) -> void:
	var e := t + sec
	while true:
		RenderingServer.render_loop_enabled = seen or sec > 0.0 and t > e - 0.35; for q: Sim.P in Net.sim.players.values(): if q.peer != w.my_id: q.stamp = Net.sim.time
		await get_tree().process_frame; if t >= e - 0.001 and w.figs.dressed(): break
	RenderingServer.render_loop_enabled = true
## A village on the tortoise, one picture per row: clock, eye, what it looks at, both in the frame of the hull, field of view. `--eye x,y,z,x,y,z` for another look, `--frames 2` for two in a row.
const VILLAGE := {village = [0.33, Vector3(36, 29, 34), Vector3(0, 13, 4), 48], village_in = [0.36, Vector3(0, 19.4, 2.4), Vector3(2.6, 18, 16), 66], village_night = [0.93, Vector3(-17, 27, 24), Vector3(0, 17, 3), 55], village_up = [0.36, Vector3(12, 25, 46), Vector3(0, 20, 2), 55], village_dark = [0.36, Vector3(0.5, 20.6, 13.5), Vector3(-3.0, 18.4, 5.0), 60]}   ## village_dark: the thick darkness, one lampstand burns and another waits to be lit
func _village() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; p.camera_owned = false; p.control = false; p.view.first_person = false; p.view.own_blend = 0.0; for q: Sim.P in s.players.values(): if q.peer != w.my_id: w.looks[q.peer] = q.guise; w.ents.dress(q.peer)
	var row: Array = VILLAGE[a.shot]; var e: Sim.Ent = s.crawlers.giant("behemoth"); if a.shot == "village_up": var o: Sim.Ent = s.spawn("airlifter", e.pos); o.yaw = e.yaw; o.driver = 99; o.hopper = e.id; e.lift = 0.5; o.cd = 0.0; o.y = s.terrain.height(e.pos.x, e.pos.y) + 24.0
	p.pos = w.terrain.at(e.pos + Vector2(46, 43).rotated(-e.yaw)); await _friends(4.0); var x: Transform3D = w.ents.view[e.id].node.transform; var u := String(a.get("eye", "")).split_floats(","); if u.size() == 6: row = [0, Vector3(u[0], u[1], u[2]), Vector3(u[3], u[4], u[5]), row[3]]
	if a.shot == "village_dark":
		var l: Array = s.parts.village.lamps(); s.seats.hold(s.players[1], e.id, Sim.WALKS); w.feature("village").put(e.id, Deck.place(l[-1]) + Vector3(1.6, 0, 0.4)); s.parts.plagues.begin("darkness"); await _friends(1.0); s.request(1, "lamp_light", [-l[-1].id]); print("SHOT village lampstands ", l.map(func(b): return Deck.place(b)), " out ", s.parts.plagues.state().out); await _friends(5.0)
	cam.fov = row[3]; cam.look_at_from_position(x * (row[1] as Vector3), x * (row[2] as Vector3)); await _friends(0.6, true)
	for i in int(a.get("frames", 1)): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out if i == 0 else String(a.out).trim_suffix(".png") + "_%d.png" % i); await _friends(0.0, true)   # two pictures of one moment: does anything flicker?
	for i in s.players.size() - 1: var q: Dictionary = w.ents.people[2 + i]; print("SHOT village %d %s %.3f m over the hull" % [q.act, x.affine_inverse() * q.at, (x.affine_inverse() * q.at).y - maxf(Deck.floor_y(x.affine_inverse() * q.at + Vector3(0, 0.3, 0)), -99.0)])
	print("SHOT ", a.shot, " pieces ", s.parts.village.deck.pieces()); get_tree().quit()
## The temple, one picture a row: clock, stages that stand, how much of the goods for the next is there, eye, what it looks at, both from the middle of the site with its front towards -Z,
## field of view, where friends stand. `--stage N --of 0.5` for another state, `--eye x,y,z,x,y,z` for another look, `--clock 0.93` by night, `--frames 2` for two in a row.
const TEMPLE := {
	temple = [0.33, 7, 0.0, Vector3(-29, 13, -39), Vector3(1, 8.5, 0), 55, [Vector3(2, 0, -18), Vector3(4, 0, -20), Vector3(-3, 0, -17)]],   # you yourself stand out of the picture
	temple_far = [0.33, 7, 0.0, Vector3(-90, 62, -200), Vector3(0, 8, 0), 40, []],
	temple_rising = [0.36, 3, 0.55, Vector3(-19, 7, -27), Vector3(1, 5, 0), 58, [Vector3(5, 0, -19)]],
	temple_court = [0.38, 7, 0.0, Vector3(-7, 2.7, -12), Vector3(4, 3.5, 2), 68, [Vector3(-3, 1, -8), Vector3(3, 1, -9)]],
	temple_hall = [0.42, 7, 0.0, Vector3(0.6, 4.4, -0.4), Vector3(-0.3, 4.2, 12), 72, [Vector3(1.6, 2, 4.4), Vector3(-1.2, 2, 6)]],
	temple_plans = [0.36, 2, 0.6, Vector3(-19, 7, -27), Vector3(1, 5, 0), 58, []]}
func _temple() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = o_hud(); p.camera_owned = false; p.control = false; p.view.first_person = false; p.view.own_blend = 0.0; for q: Sim.P in s.players.values(): if q.peer != w.my_id: w.looks[q.peer] = q.guise; w.ents.dress(q.peer)
	var row: Array = TEMPLE[a.shot]; var f := w.feature("temple"); var x: Transform3D = f.site().data.xf; var u := String(a.get("eye", "")).split_floats(","); var eye: Vector3 = row[3]; var to: Vector3 = row[4]; if u.size() == 6: eye = Vector3(u[0], u[1], u[2]); to = Vector3(u[3], u[4], u[5])
	var on := func(q: Vector3) -> Vector3: var h: Vector3 = x * q; h.y = maxf(w.terrain.height(h.x, h.z), w.solid.ground(h + Vector3.UP * 0.6, 0.6).x); return h
	eye = x * eye; eye.y = maxf(eye.y, w.terrain.height(eye.x, eye.z) + 1.7); var i := 0; for q: Sim.P in s.players.values():
		if q.peer != w.my_id: q.pos = on.call(row[6][i]) if i < row[6].size() else w.terrain.at(Vector2(x.origin.x, x.origin.z) + Vector2(300, i * 3)); q.yaw = i * 1.7; i += 1
	p.pos = w.terrain.at(Vector2(eye.x, eye.z)) if a.shot == "temple_far" else on.call(Vector3(17.5, 0, 0)); p.vel = Vector3.ZERO; p.grounded = true; s.players[1].pos = p.pos
	await _friends(12.0 if a.shot == "temple_rising" else 3.0); cam.fov = row[5]; cam.look_at_from_position(eye, x * to); if a.shot == "temple_plans": w.my_stat()[3] = {gear = 20, plate = 12}; w.hud.visible = true; w.hud.open("temple")
	await _friends(0.4, true); for k in int(a.get("frames", 1)): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out if k == 0 else String(a.out).trim_suffix(".png") + "_%d.png" % k); await _friends(0.0, true)
	print("SHOT ", a.shot, " stage ", f.stage, " shown ", snappedf(f._shown, 0.01), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); get_tree().quit()
## Scrolls in jars: `scrolls_jar` a sealed one beside an opened one, `scrolls_lake` one on the bed of a lake, `scrolls_treasury` the lost treasury, shut and then
## open. `--clock 0.92` for the night, `--eye x,y,z,x,y,z` for another look, both from the place with its front towards -Z. What the host knows is made up here.
const SCROLL_SHOTS := ["scrolls_jar", "scrolls_lake", "scrolls_treasury"]
## Riddles as a crew late in the hunt has them, with long names.
static func _scroll_word(open: bool, at: Array = [], looted: Array = []) -> Dictionary:
	var rows := [[Riddles.CLIFF, 0, 0, 7, Vector2.ZERO, ""], [Riddles.LAKE, 1, 3, 12, Vector2(0, -350), "Ilyra"], [Riddles.GRASS, 2, 6, 9, Vector2(420, 40), "Sabri of the long river"], [Riddles.KEEP, 0, 1, 23, Vector2(-60, 260), "Ada"], [Riddles.CAVERN, 0, 4, 4, Vector2(300, -500), "Tahn"]]
	var d := {rows = rows, at = [Riddles.CAVERN, Vector2(300, -300), 0.0], opened = [[Riddles.CLIFF, Vector2(0, -350), 0.0], [Riddles.LAKE, Vector2(420, 40), 0.0], [Riddles.GRASS, Vector2(-60, 260), 0.0]], ring = [Vector2(280, -320)], open = false}
	if open: rows.append([Riddles.TREASURY, 1, 2, 15, Vector2(300, -300), "Ada"]); d = {rows = rows, opened = d.opened + [[Riddles.TREASURY, Vector2(600, -200), 0.0]], open = true}
	if at: d = {rows = rows.slice(0, 1), at = at, opened = looted}
	return d
## The nearest place to p under `deep` metres of water.
func _scroll_place(p: Vector2, deep: float) -> Vector2:
	for i in 6000: var q := p + Vector2.from_angle(i * 2.4) * sqrt(i) * 4.0; if w.terrain.height(q.x, q.y) < w.terrain.level - deep: return q
	return p
func _scrolls() -> void:
	done = true; var p := w.player; var s := Net.sim; s.parts.scrolls.second(); cam = p.cam; w.hud.visible = o_hud(); p.camera_owned = false; p.control = false; p.view.first_person = false; p.view.own_blend = 0.0; var f := w.feature("scrolls")
	var lake: bool = a.shot == "scrolls_lake"; var chest: bool = a.shot == "scrolls_treasury"; var rule: Array = [] if lake else s.parts.scrolls.place(Riddles.TREASURY if chest else Riddles.CLIFF, Vector2(40, 200), RandomNumberGenerator.new()); var c: Vector2 = _scroll_place(Vector2(40, 200), 3.5) if lake else rule[1]   # where the rules would put it
	var kind := Riddles.TREASURY if chest else Riddles.LAKE if lake else Riddles.CLIFF; var yaw: float = rule[2] if chest else 0.0; var eye := Vector3(-8, 4.0, -15) if chest else Vector3(0.6, 1.3, -2.6) if lake else Vector3(1.0, 1.5, -3.0); var to := Vector3(0, 2.0, 0) if chest else Vector3(0.5, 0.45, 0)
	var u := String(a.get("eye", "")).split_floats(","); if u.size() == 6: eye = Vector3(u[0], u[1], u[2]); to = Vector3(u[3], u[4], u[5])
	var x := Transform3D(Basis(Vector3.UP, yaw), w.terrain.at(c)); eye = x * eye; to = x * to; eye.y = maxf(eye.y, w.terrain.height(eye.x, eye.z) + (0.5 if lake else 1.2)); if lake: eye.y = minf(eye.y, w.terrain.level - 0.6)
	var by := c + (Vector2(9, -12).rotated(-yaw) if chest else Vector2(5, 9) if lake else Vector2(3, -2))   # near enough that it shines, out of the picture or at its back
	p.pos = w.terrain.at(by); p.body_yaw = atan2(by.x - c.x, by.y - c.y); s.players[w.my_id].pos = p.pos; s.clock = float(a.get("clock", "0.40")); w.st.clock = s.clock; w.sky.clock = s.clock
	var shots: Array = [["", false]]; if chest: shots.append(["_open", true])
	for q: Array in shots:
		var looted: Array = [] if chest else [[kind, c + Vector2(1.3, 0.2), 0.3]]
		f.take({rows = _scroll_word(false).rows, opened = [[kind, c, yaw]], open = true} if q[1] else _scroll_word(false, [kind, c, yaw], looted))
		if q[1]: f.there[c].roll = 0.0; f._stone(f.there[c], 0.0)
		cam.fov = 55; cam.look_at_from_position(eye, to); w.tv.update(eye, 0.0); w.garden.update(eye, 0.0, true); await _friends(4.0); cam.look_at_from_position(eye, to); await _friends(0.4, true)
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "%s.png" % q[0]); print("SHOT %s%s at %s, draws %d" % [a.shot, q[0], c, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()
## `--shot smite`: the jawbone through the real rules: a swing that meets a friend and a raider with a wall behind him, the same through your own
## eyes, one that is turned, and one that meets you. `--only swing,eyes,parry,fly` takes just those.
func _caverns() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var only := String(a.get("only", "")).split(",", false); var out := String(a.out).trim_suffix(".png")
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT caverns ", n)
	var rest := func(sec: float) -> void: var e := t + sec; while t < e: await get_tree().process_frame
	var frames_ := func(k: int) -> void: for i in k: await get_tree().process_frame
	var l := Stage.caverns(s); var b: Factory.B = l[0]; var foot := Data.across(b.center()); p.control = true; s.gear["*"] = []
	for q: Factory.B in s.fac.all.values(): if not w.fac.all.has(q.id): w.placed([q.id, q.type, q.pos, q.rot, q.hp, q.recipe, ""], false)
	w.feature("caverns").hello({dug = w.terrain.nat.dug()})
	var look := func(from: Vector2, to: Vector2, up := 1.7, high := 1.4) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = 65; cam.look_at_from_position(w.terrain.at(from) + Vector3.UP * up, w.terrain.at(to) + Vector3.UP * high)
	w.hud.visible = false
	if "dig" in only: b.recipe = "24"; p.hop(w.terrain.at(b.center() + Vector2(0, 2.6))); p.weapon = 2; p.camera_owned = true; p.view.first_person = false; p.yaw = 0.0; p.pitch = -0.2; w.hud.visible = true; await rest.call(2.0); await snap.call("dig"); b.recipe = Caverns.OPEN; w.hud.open("map"); await frames_.call(8); await snap.call("map"); w.hud.close(); p.hop(w.terrain.at(foot + Vector2(0, 1.6))); await frames_.call(12); w.hud.open("map"); await frames_.call(8); await snap.call("map_below"); w.hud.close()
	if only.is_empty() or "mouth" in only: p.hop(w.terrain.at(b.center() + Vector2(3.4, 2.6))); look.call(b.center() + Vector2(5, 8), b.center(), 3.0, 1.2); await rest.call(1.5); await snap.call("mouth")
	var h: Vector3 = l[1]; var mid := Vector2(h.x, h.z); p.hop(w.terrain.at(foot + Vector2(0, 1.2)))
	if only.is_empty() or "hall" in only: p.hop(w.terrain.at(mid)); look.call(mid + Vector2(-h.y * 0.6, h.y * 0.4), mid + Vector2(3, -2), 2.4); await rest.call(1.5); await snap.call("hall")
	if only.is_empty() or "ladder" in only: p.hop(w.terrain.at(foot + Vector2(1.2, 1.6))); look.call(foot + Vector2(2.0, 4.6), foot, 2.0, 1.6); await rest.call(1.5); await snap.call("ladder")
	if only.is_empty() or "way" in only: p.hop(w.terrain.at(l[2])); look.call(l[2], l[3], 1.7); await rest.call(1.5); await snap.call("way")
	if only.is_empty() or "eyes" in only: p.hop(w.terrain.at(mid)); p.weapon = int(a.get("hand", "2")); p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; w.hud.visible = true; p.yaw = 0.6; await rest.call(3.0); await snap.call("eyes")
	p.hop(w.terrain.at(mid)); await rest.call(0.3)
	if only.is_empty() or "seam" in only: for v in w.terrain.ores: if Data.below(v.pos.x) and w.terrain.nat.reached(Factory.tile(Vector3(v.pos.x, 0, v.pos.y))): look.call(v.pos + Vector2(4, 6), v.pos, 2.2, 0.6); w.hud.visible = false; await rest.call(1.0); await snap.call("seam_" + v.item)
	if only.is_empty() or "over" in only: w.hud.visible = true; p.overview = true; await rest.call(2.5); await snap.call("over")
	set_script_done()

## `--shot clouds`: the islands Jacob's ladder leads to. `--only far,eyes,edge,neck,drift,map,evening,night,foot,tall,head,works,bolt,garden` takes just those.
func _clouds_shot() -> void:
	var p := w.player; cam = p.cam; var only := String(a.get("only", "")).split(",", false); var out := String(a.out).trim_suffix(".png"); var D := Data.CLOUD
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT clouds ", n)
	var clock := func(c: float) -> void: Net.sim.clock = c; w.st.clock = c; w.sky.clock = c; w.sky._last = -1.0
	var rest := func(sec: float) -> void: var e := t + sec; while t < e: RenderingServer.render_loop_enabled = t > e - 0.25; await get_tree().process_frame
	var m := Vector2(D.aside * Data.TILE, 0); const MID := 31.0   # the largest island lies about the middle of the square
	var drifts := []; for o in w.terrain.ores: if Data.above(o.pos.x): drifts.append(o.pos)
	drifts.sort_custom(func(x, y): return x.distance_to(m) < y.distance_to(m))
	var far: Vector2 = drifts[-1]; var drift: Vector2 = drifts[0]
	var at := func(v: Vector2, rise := 0.0) -> Vector3: return Vector3(v.x, D.floor + rise, v.y)
	var stand := func(v: Vector2) -> void: p.hop(w.terrain.at(v))
	var look := func(eye: Vector3, to: Vector3, fov := 65.0) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = fov; cam.look_at_from_position(eye, to)
	p.control = false; p.puppet = true; w.hud.visible = false
	var want := func(n: String) -> bool: return only.is_empty() or n in only
	var far_shot := func() -> void:
		var d := (m - far).normalized(); var v := far - d * 3.0; stand.call(v + d * 3.0); p.body_yaw = atan2(-d.x, -d.y)
		look.call(at.call(v - d * 4.0, 5.0), at.call(m, -6.0))
	clock.call(float(a.get("clock", "0.45")))
	var s: Sim = Net.sim; s.techs.ladder = true; var b: Factory.B = null; for i in 1500: if b == null: var q := Vector2i(8, 8) + Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i)); if s.fac.can_place("jacob", q) == "": b = s.fac.add("jacob", q, 1); s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""], 0)
	var put := func(type: String, q: Vector2i, rot := 0) -> Factory.B:
		if s.fac.can_place(type, q) != "": return null
		var n := s.fac.add(type, q, rot); s.emit.call("badd", [n.id, n.type, n.pos, n.rot, n.hp, "", ""], 0); return n
	var dt := Factory.tile(Vector3(drift.x, 0, drift.y)) - Vector2i.ONE; put.call("pot", dt); for i in 6: put.call("belt2", dt + Vector2i(2 + i, 0))
	var rods := []; for i in 3: var r: Factory.B = put.call("rod", dt + Vector2i(i * 2 - 1, -4 - i % 2)); if r: rods.append(r)
	put.call("turbine", dt + Vector2i(-4, -1)); put.call("smelter", dt + Vector2i(3, 3)); await rest.call(1.0)
	var foot := w.terrain.at(b.center()); var front := Vector3(0, 0, 1); var up := Data.skyward(b.center())
	if want.call("foot"): p.hop(foot + front * 5.0 + Vector3(1.5, 0, 0)); p.body_yaw = 0.0; look.call(foot + front * 11.0 + Vector3(-5.0, 2.4, 0), foot + Vector3.UP * 5.0); await rest.call(2.0); await snap.call("foot")
	if want.call("tall"): p.hop(foot + front * 5.0); look.call(foot + front * 40.0 + Vector3(-26.0, 9.0, 0), foot + Vector3.UP * 27.0); await rest.call(2.0); await snap.call("tall")
	if want.call("garden"): p.hop(foot + front * 5.0); w.hud.visible = true; w.hud.open("map"); await rest.call(0.6); await snap.call("garden"); w.hud.close(); w.hud.visible = false
	if want.call("head"): var h := w.terrain.at(up); p.hop(h + front * 3.0 + Vector3(1.4, 0, 0)); p.body_yaw = PI; look.call(h + front * 7.5 + Vector3(-3.5, 2.6, 0), h + Vector3.UP * 1.2); await rest.call(1.5); await snap.call("head")
	for q in ["works", "bolt"]: if want.call(q):
		stand.call(drift + Vector2(3.0, 5.0)); p.body_yaw = 0.3; look.call(at.call(drift + Vector2(7.0, 13.0), 5.0), at.call(drift + Vector2(0, -4.0), 2.0)); await rest.call(1.5)
		if q == "bolt": for r in rods: w.on_message("bolt", [r.id])
		await rest.call(0.18 if q == "bolt" else 0.3); await snap.call(q)
	if want.call("far"): far_shot.call(); await rest.call(2.0); await snap.call("far")
	if want.call("edge"):
		var d := (far - m).normalized(); var v := m + d * (MID - 5.0); stand.call(v); look.call(at.call(v - d * 1.0, 4.5), at.call(v + d * 14.0, -12.0)); await rest.call(1.5); await snap.call("edge")
	if want.call("neck"):
		var d := ((drifts[1] as Vector2) - m).normalized(); var v := m + d * (MID - 3.0); stand.call(v); look.call(at.call(v - d * 7.0 + d.orthogonal() * 5.0, 5.0), at.call(v + d * 12.0, -5.0)); await rest.call(1.5); await snap.call("neck")
	if want.call("drift"):
		stand.call(drift + Vector2(1.5, 1.0)); p.body_yaw = 0.8; look.call(at.call(drift + Vector2(4.5, 6.0), 3.0), at.call(drift, -0.2), 60.0); await rest.call(1.5); await snap.call("drift")
	if want.call("eyes"):
		stand.call(m + Vector2(0, 8)); var d := (far - m).normalized(); p.yaw = atan2(-d.x, -d.y); p.pitch = -0.08; p.puppet = false; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; w.hud.visible = true; await rest.call(2.5); await snap.call("eyes"); w.hud.visible = false; p.puppet = true
	if want.call("map"): stand.call(m); w.hud.visible = true; w.hud.open("map"); await rest.call(0.6); await snap.call("map"); w.hud.close(); w.hud.visible = false
	for q in [["evening", 0.725], ["night", 0.93]]:
		if want.call(q[0]): clock.call(q[1]); far_shot.call(); await rest.call(2.0); await snap.call(q[0])
	set_script_done()

func _smite() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; var c := _flat(s); var only := String(a.get("only", "")).split(",", false); var out := String(a.out).trim_suffix(".png")
	var b := s.join(2, "Benjamin"); b.guise = Look.any(8); Settings.profile.look = Look.to_text(Look.any(3)); w.looks[2] = b.guise; w.ents.dress(w.my_id); p.control = true; var air := [Vector3.ZERO, false]
	var step := func(sec: float) -> void:   # the friend's own machine is not here, so he is flown as it would
		var e := t + sec; while t < e - 0.001:
			RenderingServer.render_loop_enabled = t > e - 0.35; b.stamp = s.time; var dt := get_process_delta_time(); if air[1]: air[0].y -= Player.G * dt; b.pos += air[0] * dt; b.anim = Figures.TUMBLE; var g := w.terrain.height(b.pos.x, b.pos.z); if b.pos.y < g: b.pos.y = g; air[1] = false; b.anim = 0
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT smite ", n)
	var view := func(from: Vector3, to: Vector3, lens := 45.0) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = lens; cam.look_at_from_position(from, to)
	var meet := func(yaw: float) -> void: p.unbind(); p.weapon = Figures.JAWBONE; p.pos = w.terrain.at(c); p.vel = Vector3.ZERO; p.yaw = yaw; p.body_yaw = yaw; p.pitch = -0.08; b.yaw = yaw + PI; b.anim = 0; air[1] = false; s.parts.jawbone._rest.clear(); s.parts.jawbone._swung.clear(); s.parts.carry.chain.clear(); s.parts.carry.rest.clear(); s.parts.carry.row.clear(); w.tv.update(p.pos, 0.0)
	for i in 3: Stage.put(s, "wall", Vector2i((c / Data.TILE).floor()) + Vector2i(4, i - 1))   # bulwarks
	for q: Factory.B in s.fac.all.values(): if q.type == "wall" and not w.fac.all.has(q.id): w.placed([q.id, q.type, q.pos, q.rot, q.hp, "", ""], false)
	await step.call(1.5); var f := w.feature("jawbone")
	if only.is_empty() or "swing" in only:
		await meet.call(-PI * 0.5); b.pos = w.terrain.at(c + Vector2(1.2, -1.6)); var e := s.spawn("enemy", c + Vector2(2.4, 0.5), "raider"); e.house = 1; e.hp = 400.0; e.maxhp = 400.0; e.yaw = PI * 0.5; e.cd = 9.0; w.ents.dress(2)
		view.call(p.pos + Vector3(3.2, 2.6, 8.4), p.pos + Vector3(3.6, 1.5, 0)); await step.call(0.6); f.press(); await step.call(0.14); await snap.call("wind"); await step.call(0.14); f.release(); air[0] = Vector3(14 * 0.6, 8, -14 * 0.8) * Vector3(0.45, 1, 0.45); air[1] = true; b.pos = w.terrain.at(Vector2(b.pos.x, b.pos.z)) + Vector3.UP * 0.1   # nearer, so that all stay in the picture
		for i in 5: await snap.call("swing_%d" % i); await step.call(0.1)
		s.ents.erase(e.id); await step.call(0.5)
	if only.is_empty() or "eyes" in only:
		await meet.call(PI * 0.5); b.pos = w.terrain.at(c + Vector2(-2.1, 0)); w.hud.visible = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; await step.call(1.0); await snap.call("eyes_hold"); f.press(); var was := 0.0
		for q in [0.12, 0.24, 0.30, 0.36, 0.48]:
			await step.call(q - was); was = q; if q == 0.30: air[0] = Vector3(-14, 8, 0); air[1] = true
			await snap.call("eyes_%d" % roundi(q * 100))
		f.release(); w.hud.visible = false; await step.call(1.2)
	if only.is_empty() or "parry" in only:
		await meet.call(PI * 0.5); p.weapon = 1; b.pos = w.terrain.at(c + Vector2(-2.0, 0)); view.call(p.pos + Vector3(-2.4, 3.0, -7.0), p.pos + Vector3(-2.6, 1.4, 0)); b.anim = Figures.JAWBONE << 5; await step.call(0.8); b.anim = Figures.SMITE | Figures.JAWBONE << 5; await step.call(0.16); p.rmb = true; await step.call(0.12); s.request(2, "smite", [b.yaw, [w.my_id], []]); air[0] = Vector3(-7, 8, 0); air[1] = true
		for i in 3: await snap.call("parry_%d" % i); await step.call(0.13)
		p.rmb = false; await step.call(1.0)
	if only.is_empty() or "fly" in only:
		for own in [true, false]:
			await meet.call(PI * 0.5); b.pos = w.terrain.at(c + Vector2(-2.0, 0)); b.anim = Figures.JAWBONE << 5; w.hud.visible = true; p.camera_owned = true; p.view.first_person = own; p.view.own_blend = float(own); p.view.dist = 5.0; await step.call(0.8); b.anim = Figures.SMITE | Figures.JAWBONE << 5; await step.call(0.28); s.request(2, "smite", [b.yaw, [w.my_id], []]); await step.call(0.1)
			for i in 3: await snap.call("%s_%d" % ["fly_eyes" if own else "fly", i]); await step.call(0.2)
			await step.call(1.2)
	get_tree().quit()
## `--shot plagues`: what hands and friends have to do with them, a row of pictures: `--only frogs,sky,swarm,dark,herd,blood,behind,signs`. behind: the
## darkness from behind somebody on foot, lying there and at a wheel. signs: lampstands to be lit, the way to the water, the map. Wants --hud x.
func _plagues() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var out := String(a.out).trim_suffix(".png"); var f := w.feature("plagues"); var part: Part = s.parts.plagues; var crew_ := []; var c := Vector2(9, 47); var only := String(a.get("only", "frogs,sky,swarm,dark,herd,blood,behind,signs")).split(",")
	s.level = maxi(s.level, Data.PLAGUE.level); s.raid_t = 1e9; for i in 3: var q := s.join(2 + i, ["Benjamin", "Ilyra", "Tahn"][i]); q.guise = Look.any([8, 3, 5][i]); q.fair = true; q.pos = w.terrain.at(c + Vector2(i * 1.5 - 1.5, -3.0)); q.yaw = PI; w.looks[2 + i] = q.guise; crew_.append(q)
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001: RenderingServer.render_loop_enabled = t > e - 0.35; for q in crew_: q.stamp = s.time; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT plagues ", n)
	var eyes := func(at: Vector2, yaw: float, pitch: float) -> void: p.control = false; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(at); p.yaw = yaw; p.body_yaw = yaw; p.pitch = pitch; w.tv.update(p.pos, 0.0)
	var from := func(at: Vector3, to: Vector3, fov: float) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = fov; cam.look_at_from_position(at, to)
	w.hud.visible = o_hud(); await step.call(1.0)
	if "frogs" in only:
		part.begin("frogs"); for i in part.frogs.size(): part.frogs[i].at = 0; part.frogs[i].by = [w.my_id, 2, 2, 2, 2, 3, w.my_id, w.my_id][i % 8] if i < 8 else 0
		part.frogs = part.frogs.slice(0, 8); part.heads[4] = {i = 99, t = 60.0, by = "Ilyra"}; part._changed(); for k in 2: crew_[k].anim = Figures.ARMFUL << 5
		eyes.call(c, 0.0, -0.12); await step.call(1.4); await snap.call("hands"); var g := w.terrain.at(c)
		from.call(g + Vector3(0.6, 1.7, -0.6), g + Vector3(-0.2, 1.1, -3.0), 50.0); await step.call(0.4); await snap.call("held"); from.call(g + Vector3(2.4, 1.9, -1.2), g + Vector3(1.5, 1.65, -3.0), 34.0); await step.call(0.4); await snap.call("head")
		var lot: Array = part.frogs.filter(func(o): return o.by == 2); crew_[0].pos = w.terrain.at(c + Vector2(-2.0, -7.6)); await step.call(0.6)
		for o in lot: o.x = crew_[0].pos.x; o.z = crew_[0].pos.z; part._hop(o)
		var to := w.terrain.at(Vector2(lot[0].x, lot[0].z)); from.call(to + Vector3(3.4, 1.3, 2.6), to + Vector3(0, 0.6, 0), 50.0); await step.call(0.1); part._changed(); for i in 3: await step.call(0.13); await snap.call("hop%d" % i)
		part.finish(false); part.heads.clear(); await step.call(0.5)
	if "sky" in only:
		for k: String in Data.PLAGUE.names: part.begin(k, true); part.now.t = 1.0; var g := w.terrain.at(c); from.call(g + Vector3(0, 3.0, 6.0), g + Vector3(-8.0, 5.0, -12.0), 70.0); f.view._amount = 0.0; f.state(part.state()); f._left = 1.0; f.view._tint(9.0); await step.call(0.5); await snap.call("omen_" + k); part.now = {}; f.state({}); f.view._tint(99.0); f.view._tint(99.0)
	if "swarm" in only:
		part.begin("locusts"); var x: Factory.B = s.fac.of("turbine")[3]; var at: Vector2 = x.center(); part._fly(at + Vector2(24, 26), at); await step.call(1.0); var g := w.terrain.at(at); from.call(g + Vector3(9, 2.2, 13), g + Vector3(2, 5.0, 2), 65.0); await step.call(0.5); await snap.call("fly"); from.call(g + Vector3(3.0, 1.9, 5.2), g + Vector3(-0.4, 2.3, 0), 60.0); await step.call(7.0); await snap.call("eat"); part.finish(true); await step.call(1.3); await snap.call("leave")
	if "dark" in only:
		for i in Stage.STANDS.size(): var x := s.fac.add("lampstand", Stage.STANDS[i], 1); w.placed([x.id, x.type, x.pos, x.rot, x.hp, "", ""], false)
		part.begin("darkness"); part.now.out.clear(); w.sky.gloom = 1.0; var l := Vector2(-3, 25); for i in 3: crew_[i].pos = w.terrain.at(l + Vector2(9.0 + i, 20.0 - i * 4.5)); crew_[i].yaw = -1.2
		for d: float in [8.0, 12.0, 20.0]: eyes.call(l + Vector2(3.0, d), 0.12, -0.04); await step.call(4.0); await snap.call("dark%d" % d)
		eyes.call(l + Vector2(0, 26.0), -1.1, -0.04); await step.call(3.5); await snap.call("friends"); part.finish(false); await step.call(4.0)
	if "herd" in only:   # white lambs and dark ravens, in two rows from 4 to 22 m, the nearest somebody's own
		var b_ := w.feature("beasts"); Net.swift.disconnect(w._swift); var o := Vector2(60, 215); for i in 3: crew_[i].pos = w.terrain.at(o + Vector2(-60, i * 3.0))
		for dark in [false, true]:
			if dark: part.begin("darkness"); w.sky.gloom = 1.0
			eyes.call(o, 0.0, -0.06); b_.view = NativeHerdView.new(); b_.view.level = w.garden.level; var l := []; for i in 6: l.append(["lamb", o + Vector2(-1.5 - i * 0.5, -4.0 - i * 3.6), 1.2, 0, 0.0, 0.0]); l.append(["raven" if i % 2 else "lion", o + Vector2(1.5 + i * 0.5, -4.0 - i * 3.6), -1.2, 0, 0.0, 0.0])
			var t0 := t; while t - t0 < 4.0: var b := Stage.beasts(t - t0, l); b[6] |= 128; b_.swift(b); await step.call(0.1)
			await snap.call("herd_dark" if dark else "herd")
		part.finish(false); Net.swift.connect(w._swift); await step.call(4.0)
	if "blood" in only:
		part.begin("blood"); var q: Array = part.now.springs[0]; var m := Vector2(q[0], q[1]); var o := m.normalized(); var i := 0; while i < 60 and w.terrain.wet(m.x - o.x * i, m.y - o.y * i): i += 1
		var b := m - o * (i + 1.0); p.pos = w.terrain.at(b); p.body_yaw = atan2(-o.x, -o.y); from.call(w.terrain.at(b - o * 7.0 + o.orthogonal() * 3.0) + Vector3.UP * 4.2, w.terrain.at(m), 60.0); await step.call(1.6); await snap.call("reddens"); await step.call(4.0); await snap.call("red")
		q[2] = true; f.view.cast(0, p.pos + Vector3.UP * 1.2); f.state(part.state()); await step.call(0.4); await snap.call("cast"); await step.call(2.0); await snap.call("heals"); await step.call(5.0); await snap.call("clear"); part.finish(false); await step.call(4.0)
	if "behind" in only:
		var stand := s.fac.at(Stage.STANDS[0]); if stand == null: stand = s.fac.add("lampstand", Stage.STANDS[0], 1); w.placed([stand.id, stand.type, stand.pos, stand.rot, stand.hp, "", ""], false)
		part.begin("darkness"); part.now.out.clear(); w.sky.gloom = 1.0; for i in 3: crew_[i].pos = w.terrain.at(Vector2(-60, 20 + i * 3))
		var third := func(at: Vector2, yaw: float, pitch: float, far: float) -> void: p.control = false; p.camera_owned = true; p.view.first_person = false; Settings.v.cab = false; p.view.own_blend = 0.0; p.pos = w.terrain.at(at); p.yaw = yaw; p.body_yaw = yaw; p.pitch = pitch; p.view.dist = far; w.tv.update(p.pos, 0.0)
		for far: float in [4.4, 12.0]: third.call(Vector2(9, 47), 0.4, -0.15, far); await step.call(2.5); await snap.call("behind%d" % far)
		third.call(Stage.STANDS[0] * 2.0 + Vector2(4, 9), 0.4, -0.15, 8.0); await step.call(2.5); await snap.call("behind_light")
		third.call(Vector2(9, 47), 0.4, -0.15, 8.0); p.pitch = -1.0; p.overview = true; await step.call(2.5); await snap.call("above"); p.overview = false
		var ways := {harvester = Vector2(30, 70), leviathan = Vector2(60, 110)}
		for k: String in ways: var e := s.spawn("harvester", ways[k], k if k != "harvester" else ""); await step.call(1.0); p.riding.enter(e.id, e.pos, 0.4); p.yaw = 0.4; p.pitch = -0.2; p.view.dist = 5.0; await step.call(3.0); await snap.call("wheel_" + k); p.riding.enter(0, e.pos, 0.4); s.ents.erase(e.id); await step.call(0.5)
		part.finish(false); await step.call(4.0)
	if "signs" in only:
		var at := Vector2(Stage.STANDS[0] * 2) + Vector2(1, 1); for q in Stage.STANDS: if s.fac.at(q) == null: var x := s.fac.add("lampstand", q, 1); w.placed([x.id, x.type, x.pos, x.rot, x.hp, "", ""], false)
		await step.call(1.0); part.begin("darkness"); w.sky.gloom = 1.0; eyes.call(at + Vector2(0.4, 2.6), 0.1, -0.1); await step.call(3.7); p.control = true; await step.call(0.3); await snap.call("out"); p.control = false; f.use({use = "light", id = s.fac.at(Stage.STANDS[0]).id}); await step.call(0.2); await snap.call("lit"); await step.call(1.5); await snap.call("lit2"); part.finish(false); await step.call(4.0)
		part.begin("frogs"); part.frogs[0].at = 0; part.frogs[0].by = w.my_id; part._changed(); eyes.call(c, 0.0, -0.12); await step.call(1.5); await snap.call("way"); w.hud.open("map"); w.hud.chart.zoom = 5.0; w.hud.chart.at = at; await step.call(1.0); await snap.call("map_frogs"); part.finish(false)
		part.begin("locusts"); var m: Vector2 = (s.fac.of("turbine")[3] as Factory.B).center(); part._fly(m, m); await step.call(1.0); await snap.call("map_locusts"); part.finish(false); part.begin("blood"); w.hud.chart.zoom = 3.0; await step.call(1.0); await snap.call("map_blood"); part.finish(false)
	get_tree().quit()

## `--shot wonders`: the altar and what is called there, a row of pictures: `--only altar,road,rock,cloud,page`. Wants --hud x for the last one.
## The prayer before a raid and the sword of light. --only pray,aim,fall,blow,stand,film
func _prayer() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "pray,aim,fall,blow,stand")).split(","); var f := w.feature("prayer"); var P: Prayer = s.parts.prayer; var crew_ := []
	s.level = 8; s.raids_won = 1; s.raid_t = 1e9; s.storage.refined = 60; s.clock = float(a.get("clock", "0.72")); w.sky.clock = s.clock; p.control = true; p.weapon = 1; var c := Vector2.ZERO; var low := INF
	for i in 600:   # level and open ground near home, where a prayer counts
		var q := s.home() + Vector2.from_angle(i * 2.4) * (38.0 + i * 0.1); var hs := range(20).map(func(k): var o := q + Vector2.from_angle(k * TAU / 10.0) * (6.0 if k < 10 else 15.0); return s.terrain.height(o.x, o.y)); var d: float = hs.max() - hs.min()
		if d < low and hs.min() > s.fac.water + 0.5 and range(20).all(func(k): return s.fac.at(Factory.tile(Vector3(q.x + (k % 5 - 2) * 4.0, 0, q.y - (k / 5) * 5.0))) == null): low = d; c = q
	for i in 2: var q := s.join(2 + i, ["Benjamin", "Ilyra"][i]); q.guise = Look.any([8, 3][i]); q.fair = true; w.looks[2 + i] = q.guise; crew_.append(q)
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001: RenderingServer.render_loop_enabled = t > e - 0.3; for q: Sim.P in crew_: q.stamp = s.time; s.players[1].hp = 100.0; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT prayer ", n)
	var from := func(at: Vector3, to: Vector3, fov: float) -> void: p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = fov; cam.look_at_from_position(at, to); w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true)
	var foes := func() -> Array:
		s.ents.clear(); var l := []; var i := 0
		for q: Array in [["raider", Vector2(0, -11)], ["duelist", Vector2(-3.4, -14)], ["raider", Vector2(3.8, -13)], ["gunner", Vector2(1.6, -19)]]: var e := s.spawn("enemy", c + q[1], q[0]); e.house = 0; e.maxhp = Data.ENEMIES[q[0]].hp; e.hp = e.maxhp; e.state = "stagger"; e.t = -1e6; e.yaw = PI + 0.2 * (i - 1); i += 1; l.append(e)
		return l
	var kneel := func(on: bool) -> void: s.players[1].anim = 15 if on else 0; p.control = not on; p.tools.kneel_t = 1e6 if on else 0.0; for q: Sim.P in crew_: q.anim = 15 if on else 0
	p.pos = w.terrain.at(c); p.yaw = 0.0; p.body_yaw = 0.0; crew_[0].pos = w.terrain.at(c + Vector2(2.2, -0.7)); crew_[0].yaw = 1.0; crew_[1].pos = w.terrain.at(c + Vector2(0.9, -2.5)); crew_[1].yaw = PI - 0.3; w.hud.visible = o_hud(); await step.call(0.8)
	var g := w.terrain.at(c)
	if "pray" in only:
		s.raid = {house = 0, state = "warn", t = 45.0, ang = 0.0, budget = 5.0, n = 0, band = 1, style = "plain", lost = 0, helped = -1}; kneel.call(true); await step.call(5.5); from.call(g + Vector3(-5.2, 2.5, 4.6), g + Vector3(1.0, 0.8, -1.0), 48.0); await step.call(0.5); await snap.call("pray"); kneel.call(false); s.raid = {}; await step.call(1.0)
	if "aim" in only:
		foes.call(); w.hud.visible = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.control = true; p.pitch = -0.04; p.tools.kneel_t = 0.0; crew_[0].pos = w.terrain.at(c + Vector2(-5, 3)); crew_[1].pos = w.terrain.at(c + Vector2(5, 3)); await step.call(1.5); await snap.call("aim"); print("SHOT tip ", f.tip()); w.hud.visible = o_hud()
	for q: Array in [["fall", 0.40, Vector3(-10.5, 1.4, 4.0), 6.6, 66.0], ["blow", 0.62, Vector3(-8.0, 1.6, 1.5), 3.4, 58.0], ["stand", 0.95, Vector3(8.5, 1.8, 2.0), 3.9, 60.0]]:
		if not q[0] in only: continue
		var l: Array = foes.call(); await step.call(0.8); P.rest.clear(); s.storage.refined = 60; var e: Sim.Ent = l[0]; var to := w.terrain.at(e.pos); from.call(to + Vector3(q[2].x, 0, q[2].z) + Vector3.UP * q[2].y, to + Vector3.UP * q[3], q[4]); s.players[1].pos = p.pos; f._fall.clear(); P.request(s.players[1], "sword", [e.id]); f._call(e.id, e.pos, true); await step.call(q[1]); await snap.call(q[0]); await step.call(2.0)
	if "film" in only:   # they kneel, the raiders come, the sword falls. One picture for every second one of the game
		var film := func(sec: float) -> void:
			var e := t + sec; while t < e - 0.001: for q: Sim.P in crew_: q.stamp = s.time; s.players[1].hp = 100.0; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s_film_%06d.jpg" % [out, roundi(t * 1000.0)], 0.93); await get_tree().process_frame
		s.ents.clear(); s.raid = {house = 0, state = "warn", t = 45.0, ang = 0.0, budget = 5.0, n = 0, band = 1, style = "plain", lost = 0, helped = -1}; crew_[0].pos = w.terrain.at(c + Vector2(2.2, -0.7)); crew_[1].pos = w.terrain.at(c + Vector2(0.9, -2.5)); p.pos = w.terrain.at(c); kneel.call(true); from.call(g + Vector3(-5.2, 2.3, 4.6), g + Vector3(1.0, 0.8, -1.0), 48.0); await step.call(4.6); await film.call(2.2)
		kneel.call(false); s.raid = {}; var l: Array = foes.call(); for e: Sim.Ent in l: e.state = "walk"; e.t = 0.0; e.pos += Vector2(0, -7)
		from.call(g + Vector3(-4.4, 2.0, 3.4), g + Vector3(1.0, 2.6, -9.0), 62.0); await step.call(0.4); await film.call(1.3); P.rest.clear(); s.storage.refined = 60; var one: Sim.Ent = l[0]; if s.ents.has(one.id): P.request(s.players[1], "sword", [one.id]); f._call(one.id, one.pos, true)
		await film.call(2.3); print("SHOT film")
	get_tree().quit()
## `--shot visions` shows the five of them from behind whoever kneels, one picture each at its best second, `--only bones,wheels,statue,writing,ladder`. `--at 2,5,9`: at these seconds instead.
## `--eyes 1`: through their own eyes. `--hud 1`. `--only light,stone,jars,host,wall` shows what stands there before and afterwards. `--stay FILE`: goes on with whatever is written into it.
const VISION := {bones = 7.9, wheels = 8.0, statue = 4.6, writing = 7.0, ladder = 7.5, light = 0.0, stone = 0.0, jars = 0.0, host = 0.0, wall = 0.0}
## `--shot visions --reel 1`: how it goes. Somebody comes to the light and kneels, sees the wheels, and digs up the jars. Every frame is kept, so with `--fixed-fps 15`.
## Fifteen pictures to a second: start it with --fixed-fps 15.
func _visions_reel() -> void:
	var s := Net.sim; var v: Visions = s.parts.visions; var p := w.player; var lens := p.cam; var out := String(a.out).trim_suffix(".png"); s.level = maxi(s.level, 5); s.raid_t = 1e9; s.storm_t = 1e9; s.parts.dev.still = true; s.clock = 0.86; w.st.clock = 0.86; w.sky.clock = 0.86
	Settings.profile.look = Look.to_text(Look.any(3)); w.ents.dress(w.my_id); w.hud.visible = true; p.control = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; p.weapon = 0; var me: Sim.P = s.players[w.my_id]; me.pos = w.terrain.at(Vector2(0, 40)); var r := v._dice(int(a.get("dice", "3")))
	v.last = roundi(v.now()); var at := v._place(r); var d := {place = v._hoard(at, r)}; var way: Vector2 = w.feature("visions")._choose("wheels", at, d); var way3 := Vector3(way.x, 0, way.y); p.hop(w.terrain.at(at - way * 8.0)); v.light = {at = at, kind = "wheels", data = d}
	var n := [0]; var eye := [Vector3.ZERO, Vector3.ZERO]; w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true); await _blind(30)
	var shoot := func(sec: float, walk: float, look: Vector3, back: float, up: float, rise: float, each: Callable) -> void:   # the camera goes after them, softly
		for i in roundi(sec * 15.0):
			p.yaw = atan2(-look.x, -look.z); p.body_yaw = p.yaw; p.pitch = rise; if walk > 0.0: _go(p, walk)
			else: p.ground_speed = 0.0; p.vel = Vector3.ZERO
			each.call(); me.pos = p.pos; me.stamp = s.time; var o := p.pos - look * back + look.cross(Vector3.UP) * 1.35; o.y = maxf(p.pos.y + up, w.terrain.height(o.x, o.z) + 0.8); var to := p.pos + look * 12.0 + Vector3.UP * (1.2 + 12.0 * tan(rise)); if eye[0] == Vector3.ZERO: eye[0] = o; eye[1] = to
			eye[0] = eye[0].lerp(o, 0.16); eye[1] = eye[1].lerp(to, 0.10); lens.fov = 62.0; lens.look_at_from_position(eye[0], eye[1])
			var had := FileAccess.file_exists(out + "_%04d.jpg" % (n[0] + 12)); RenderingServer.render_loop_enabled = not had   # a film that was cut short goes on where it ended
			if had: await get_tree().process_frame
			else: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(out + "_%04d.jpg" % n[0], 0.95)
			n[0] += 1
			if n[0] % 15 == 0: print("SHOT reel ", n[0], " ", w.feature("visions").kind, " ", snappedf(w.feature("visions").t, 0.1), " ", w.feature("visions")._jars.visible)
	await shoot.call(2.7, 2.8, way3, 4.6, 2.3, 0.02, func(): pass)
	await shoot.call(1.2, 0.0, way3, 4.6, 2.2, 0.05, func(): p.tools.kneel_t = 1e9; me.anim = Figures.KNEEL)
	await shoot.call(Data.VISIONS.time.wheels + 0.8, 0.0, way3, 4.8, 2.0, 0.26, func(): p.tools.kneel_t = 1e9; me.anim = Figures.KNEEL)
	await shoot.call(1.2, 0.0, way3, 4.6, 2.2, 0.0, func(): p.tools.kneel_t = 0.0; me.anim = 0)
	var hoard: Vector2 = d.place; way3 = Vector3(hoard.x - at.x, 0, hoard.y - at.y).normalized(); p.hop(w.terrain.at(hoard - Vector2(way3.x, way3.z) * 5.9 + Vector2(way3.z, -way3.x) * 1.7)); me.pos = p.pos;   # the jars come up beside them
	eye[0] = Vector3.ZERO; w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true); await _blind(30)
	await shoot.call(1.5, 2.8, way3, 4.0, 2.2, -0.12, func(): pass)
	v.signs.get("wheels", {dug = 0.0}).dug = 2.0; await shoot.call(4.4, 0.0, way3, 4.0, 2.2, -0.16, func(): p.lmb = true; me.mine = true)
	p.lmb = false; me.mine = false; await shoot.call(3.2, 0.0, way3, 4.2, 2.0, -0.12, func(): p.lmb = false; me.mine = false)
	print("SHOT visions done"); get_tree().quit()
func _visions() -> void:
	if a.has("reel"): await _visions_reel(); return
	var s := Net.sim; var v: Visions = s.parts.visions; var f := w.feature("visions"); var p := w.player; var lens := p.cam; var out := String(a.out).trim_suffix(".png"); s.level = maxi(s.level, 5); s.raid_t = 1e9; s.parts.dev.still = true; Settings.profile.look = Look.to_text(Look.any(3)); w.ents.dress(w.my_id); w.hud.visible = a.has("hud")
	s.parts.strongholds._look(); await _blind(6); var asked := a
	while true:
		var only := String(asked.get("only", "")).split(",", false); var eyes := asked.has("eyes")
		for n: String in VISION:
			if only and not n in only: continue
			f._stop(); s.clock = 0.86; w.st.clock = 0.86; w.sky.clock = 0.86; v.signs.clear(); v.light = {}; for e: Sim.Ent in s.ents.values(): if e.sub == "light": s.ents.erase(e.id)
			var kind: String = {light = "wheels", stone = "ladder", jars = "wheels", host = "bones", wall = "statue"}.get(n, n); var r := v._dice(int(asked.get("dice", "3"))); s.players[1].pos = w.terrain.at(Vector2(0, 40)); var at := v._place(r); if not at.is_finite(): at = _flat(s)
			var field := 1; var d: Dictionary = {bones = {house = 0, ang = (at - s.home()).angle(), dark = false}, wheels = {place = v._hoard(at, r)}, statue = {field = field}, writing = {what = "power", n = 100}, ladder = {stone = at}}[kind]; var way: Vector2 = f._choose(kind, at, d); var look := Vector3(way.x, 0, way.y); var side := look.cross(Vector3.UP); var here := w.terrain.at(at)
			match n:
				"light": v.light = {at = at, kind = kind, data = d}
				"stone": v.signs.ladder = {stone = at, until = INF}
				"jars": f.fx("jars", here, 0)
				"host": v._rise(d.merged({ang = way.angle()})); var i := 0; for e: Sim.Ent in s.ents.values(): if e.sub == "light": e.pos = at + way.orthogonal() * (i - 3.5) * 1.7 + way * 5.0; e.post = e.pos; e.yaw = atan2(way.x, way.y); i += 1
				"wall": v.signs.statue = {field = field, blows = 0, open = true, until = INF}; at = Forts.out(w.terrain, field, Forts.WEAK[field][0] * 1.7); here = w.terrain.at(at); look = Vector3(w.terrain.outposts[field].x, 0, w.terrain.outposts[field].y) - Vector3(at.x, 0, at.y); look = look.normalized(); side = look.cross(Vector3.UP)
			if n == "host": for i in 7: var e := s.spawn("guard", at + way.orthogonal() * (i - 3.0) * 1.8 + way * (5.0 + i % 2), "light"); e.house = 0; e.band = 9; e.maxhp = 9e9; e.hp = 9e9; e.state = "idle"; e.post = e.pos; e.yaw = atan2(way.x, way.y)
			p.control = false; p.camera_owned = eyes; p.view.first_person = eyes; p.view.own_blend = float(eyes); p.pos = here; p.vel = Vector3.ZERO; p.weapon = 0; p.yaw = atan2(-look.x, -look.z); p.body_yaw = p.yaw; p.pitch = f.PITCH.get(kind, 0.0); p.tools.kneel_t = 1e9 if VISION[n] > 0.0 else 0.0
			w.tv.update(here, 0.0); w.on_message("state", s.views.slow_state()); w.garden.update(here, 0.0, true); await _blind(8); if VISION[n] > 0.0: f.begin(kind, at, d); w.garden.update(here, 0.0, true)
			await _blind(20); var times := Array(String(asked.get("at", str(VISION[n]))).split(",", false)) if VISION[n] > 0.0 else [0.0]
			if asked.has("film"): times = range(int(float(asked.film) * float(Data.VISIONS.time[kind]))).map(func(i): return i / float(asked.film))
			for i in times.size():
				var to_file := out + "_%s%s.%s" % [n, "" if times.size() == 1 else "_%03d" % i, "jpg" if asked.has("film") else "png"]; if FileAccess.file_exists(to_file) and asked.has("film"): continue
				for k in 3:
					if VISION[n] > 0.0: f.t = float(times[i]) - 1.0 / 30.0; f._fade = minf(1.0, float(times[i]) / 1.3) * clampf((Data.VISIONS.time[kind] - float(times[i])) / 1.3, 0.0, 1.0); f._turned[0] = 1.0; p.tools.kneel_t = 1e9
					p.trauma = 0.0; s.clock = 0.86; w.st.clock = 0.86; p.yaw = atan2(-look.x, -look.z); if not eyes: lens.fov = 62.0; var o := here - look * 4.6 + side * 1.35; o.y = maxf(here.y + 2.15, w.terrain.height(o.x, o.z) + 1.0); lens.look_at_from_position(o, o + look.rotated(side, f.PITCH.get(kind, -0.02) + 0.02) * 10.0)
					RenderingServer.render_loop_enabled = k > 0; if k == 2: await RenderingServer.frame_post_draw
					else: await get_tree().process_frame
				var im := get_viewport().get_texture().get_image(); if asked.has("film"): im.save_jpg(to_file, 0.95)
				else: im.save_png(to_file)
				print("SHOT visions ", n, " ", times[i], " eye ", w.sky.env.tonemap_exposure)
			p.tools.kneel_t = 0.0
		if not a.has("stay"): break
		while not FileAccess.file_exists(a.stay): OS.delay_msec(500); await get_tree().process_frame
		asked = JSON.parse_string(FileAccess.get_file_as_string(a.stay)); DirAccess.remove_absolute(a.stay); if asked.has("quit"): break
		if asked.has("out"): out = asked.out
		for m: Array in f._mats.values() + [[f._vm, f._bits.pane_mat]]: for q: ShaderMaterial in m: var code := FileAccess.get_file_as_string(q.shader.resource_path); if code != q.shader.code: q.shader.code = code
		for q: Array in asked.get("set", []): for m: ShaderMaterial in ([f._vm] if q[0] == "veil" else f._mats[q[0]]): m.set_shader_parameter(q[1], Color(q[2]) if q[2] is String else q[2])
	print("SHOT visions done"); get_tree().quit()
func _wonders() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var out := String(a.out).trim_suffix(".png"); var part: Wonders = s.parts.wonders; var crew_ := []; var only := String(a.get("only", "altar,road,rock,cloud,page")).split(",")
	s.level = maxi(s.level, 5); s.raid_t = 1e9; s.techs.wonders = true
	for i in 3: var q := s.join(2 + i, ["Benjamin", "Ilyra", "Tahn"][i]); q.guise = Look.any([8, 3, 5][i]); q.fair = true; q.pos = w.terrain.at(Vector2(9 + i, 47)); w.looks[2 + i] = q.guise; crew_.append(q)
	var step := func(sec: float) -> void:
		var e := t + sec; while t < e - 0.001: get_viewport().disable_3d = t < e - 0.14; for q in crew_: q.stamp = s.time; await get_tree().process_frame
		get_viewport().disable_3d = false
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT wonders ", n)
	var from := func(at: Vector3, to: Vector3, fov: float) -> void: p.control = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = fov; cam.look_at_from_position(at, to); w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true)
	var eyes := func(at: Vector2, yaw: float, pitch: float) -> void: p.control = false; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(at); p.yaw = yaw; p.body_yaw = yaw; p.pitch = pitch; w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true)
	var call_ := func(k: String) -> void: s.players[1].pos = p.pos; part.called.erase(k); part.ready[k] = true; part.request(s.players[1], "wonder", [k, p.pos.x, p.pos.z, p.yaw])
	w.hud.visible = o_hud(); await step.call(0.5); var altar: Factory.B = null
	for i in 400: var q := Vector2i(Vector2.from_angle(i * 2.4) * (8.0 + i * 0.05)); if s.fac.can_place("altar", q, 0) == "": altar = s.fac.add("altar", q, 0); w.placed([altar.id, "altar", q, 0, altar.hp, "", ""], false); break
	var home := w.terrain.at(altar.center())
	if "altar" in only:
		p.pos = home + Vector3(1.0, 0, 3.2); p.pos.y = w.terrain.height(p.pos.x, p.pos.z); p.body_yaw = 0.3; altar.data.life = 1.0; from.call(home + Vector3(3.6, 2.6, 5.2), home + Vector3(0, 1.0, 0), 50.0); await step.call(1.0); await snap.call("altar")
	if "road" in only:
		var best := []; var yaw := 0.0; var foot := Vector2.ZERO
		for i in 6000:
			var spot := Vector2.from_angle(i * 2.39996) * sqrt(i) * 9.0; if best or w.terrain.wet(spot.x, spot.y): continue
			var y := i * 0.7; var l := Wonders.crossing(w.terrain, spot, y); if l and l[0].distance_to(l[1]) > 24.0 and l[0].distance_to(l[1]) < 50.0 and l[0].distance_to(spot) < 3.0 and w.terrain.level - w.terrain.height((l[0].x + l[1].x) * 0.5, (l[0].y + l[1].y) * 0.5) > 2.5: best = l; yaw = y; foot = spot
		var d: Vector2 = (best[1] - best[0]).normalized(); var side := d.orthogonal(); var len_: float = best[0].distance_to(best[1]); p.pos = w.terrain.at(foot); p.yaw = yaw; p.body_yaw = yaw; print("SHOT road ", best, " ", len_)
		var hi := func(at: Vector2, up: float) -> Vector3: return Vector3(at.x, maxf(w.terrain.height(at.x, at.y), w.terrain.level) + up, at.y)
		from.call(hi.call(best[0] - d * 7.0 + side * 5.0, 5.0), hi.call(best[0] + d * len_ * 0.4, -1.0), 65.0); await step.call(0.6); call_.call("waters"); await step.call(0.5); await snap.call("opens"); await step.call(2.0); await snap.call("open")
		for i in 3: crew_[i].pos = w.terrain.at(best[0] + d * (len_ * (0.35 + 0.1 * i)) + side * (i - 1) * 1.4); crew_[i].yaw = yaw; crew_[i].moving = true
		eyes.call(best[0] + d * len_ * 0.18, yaw, 0.05); await step.call(1.0); await snap.call("walk"); from.call(hi.call(best[0] + d * len_ * 0.5 - side * 22.0, 14.0), hi.call(best[0] + d * len_ * 0.5, -1.0), 60.0); await step.call(0.5); await snap.call("above")
		var q: Vector2 = best[0] + d * len_ * 0.5 + side * 6.5; from.call(Vector3(q.x, w.terrain.height(q.x, q.y) + 1.0, q.y), Vector3(q.x, w.terrain.height(q.x, q.y) + 1.4, q.y) - Vector3(side.x, 0, side.y) * 5.0, 65.0); await step.call(0.5); await snap.call("under")
		from.call(hi.call(best[0] - d * 7.0 + side * 5.0, 5.0), hi.call(best[0] + d * len_ * 0.4, -1.0), 65.0); part.on.waters.t = 0.3; await step.call(0.8); await snap.call("shuts"); await step.call(2.0); await snap.call("shut")
	if "rock" in only:
		var q := Vector2(60, 215); p.pos = w.terrain.at(q); p.yaw = 0.4; p.body_yaw = 0.4; call_.call("rock"); from.call(w.terrain.at(q) + Vector3(3.4, 2.0, 1.6), w.terrain.at(q + Wonders.way(0.4) * 3.5) + Vector3.UP * 1.1, 55.0); await step.call(0.7); await snap.call("rises"); await step.call(2.0); await snap.call("rock")
	if "cloud" in only:
		var q := Vector2(60, 215); p.pos = w.terrain.at(q); for i in 3: crew_[i].pos = w.terrain.at(q + Vector2(-2 + i * 2, -3 - i)); crew_[i].moving = false
		call_.call("cloud"); from.call(w.terrain.at(q + Vector2(30, 48)) + Vector3.UP * 11.0, w.terrain.at(q) + Vector3.UP * 14.0, 60.0); await step.call(5.0); await snap.call("cloud"); eyes.call(q, 0.6, 0.15); await step.call(0.5); await snap.call("beneath")
		s.clock = 0.93; w.st.clock = 0.93; w.sky.clock = 0.93; await step.call(0.6); await snap.call("beneath_night"); from.call(w.terrain.at(q + Vector2(30, 48)) + Vector3.UP * 11.0, w.terrain.at(q) + Vector3.UP * 14.0, 60.0); await step.call(0.5); await snap.call("night")
	if "page" in only:
		part.on = {}; part.called = {sun = s.day()}; part.ready = {waters = true}; s.storage.merge({glass = 900, canned = 40, fuel = 300, steel = 90}, true); p.pos = home + Vector3(1.0, 0, 3.2); w.hud.open("wonders"); await step.call(1.5); await snap.call("page")
	get_tree().quit()

## `--shot bells`: somebody on broken steps behind a friend, by their own eyes and from outside, and the bells on several backs. `--only bench`: pressing them at the shop. `cloak`: on one that flies. Use --hud x.
func _bells() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var c := _flat(s); var out := String(a.out).trim_suffix(".png"); var f := w.feature("bells"); s.storage.plate = 90; var crew_ := []
	@warning_ignore("incompatible_ternary")
	for i in 4: var q := s.join(2 + i, ["Benjamin", "Ilyra", "Tahn", "Sabri"][i]); q.guise = Look.any([8, 3, 5, 12][i]); q.guise[Look.CLOAK] = int(i == 1); q.fair = true; q.pos = w.terrain.at(c + Vector2(-1.3 if i == 0 else -4.0 - i * 1.3, 0 if i == 0 else -1.0)); q.yaw = PI * 0.5; w.looks[2 + i] = q.guise; crew_.append(q)
	var step := func(sec: float, walk := 0.0) -> void:
		var e := t + sec; while t < e - 0.001:
			RenderingServer.render_loop_enabled = t > e - 0.35; for q in crew_: q.stamp = s.time; q.pos = w.terrain.at(Vector2(q.pos.x - walk * get_process_delta_time(), q.pos.z)); q.moving = walk > 0.0
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT bells ", n)
	if a.get("only", "") == "bench":
		p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(c); w.tv.update(p.pos, 0.0); (s.players[1] as Sim.P).pos = p.pos; s.parts.bells.have.clear(); f.n = 0; var shop := s.fac.add("workshop", Factory.tile(p.pos) + Vector2i(2, 0), 0)
		w.placed([shop.id, shop.type, shop.pos, shop.rot, shop.hp, "", ""], false); await step.call(0.5)
		w.hud.visible = true; w.hud.open("workshop"); await step.call(0.8)
		for q: ScrollContainer in w.hud.win.find_children("*", "ScrollContainer", true, false): q.scroll_vertical = 9999
		await step.call(0.4); await snap.call("bench"); f._cast(); await step.call(0.3); await snap.call("cast")
		get_tree().quit(); return
	if a.get("only", "") == "cloak":
		var z: Sim.P = crew_[1]; w.hud.visible = false; p.camera_owned = false; p.view.first_person = false; p.pos = w.terrain.at(c + Vector2(6, 6)); cam.fov = 40.0; s.parts.bells.worn[z.peer] = {by = "Benjamin", t = 0.0, knelt = 0.0, stood = false}; await step.call(0.6)
		for q in [["run", 7.0, 0], ["fly", 7.0, Figures.TUMBLE]]:
			z.anim = q[2]; for i in 3: await step.call(0.45 if i == 0 else 0.16, q[1]); cam.look_at_from_position(z.pos + Vector3(1.8, 2.2, 1.6), z.pos + Vector3.UP * 0.9); await snap.call("%s_%d" % [q[0], i])
		get_tree().quit(); return
	p.control = true; p.pos = w.terrain.at(c); p.yaw = PI * 0.5; p.body_yaw = p.yaw; p.pitch = -0.25; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; w.tv.update(p.pos, 0.0); w.hud.visible = o_hud(); s.parts.bells.have[w.my_id] = 3; f.n = 3; _key(KEY_C, true); await step.call(2.5); await snap.call("offer"); p.use.now(); await step.call(0.12); await snap.call("pin"); await step.call(0.5); await snap.call("pinned")
	w.hud.visible = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = 40.0; cam.look_at_from_position(p.pos + Vector3(1.6, 1.7, 3.9), p.pos + Vector3(-0.7, 0.95, 0)); await step.call(0.4); await snap.call("sneak"); _key(KEY_C, false)
	for q in crew_: s.parts.bells.worn[q.peer] = {by = "Ilyra", t = 0.0, knelt = 0.0, stood = false}
	for q in [["near", Vector3(1.5, 1.35, 0.7), -1.3, 34.0], ["row", Vector3(3.6, 1.7, 1.6), -3.5, 45.0]]:
		var at := w.terrain.at(c); if q[0] == "row": p.pos = w.terrain.at(c + Vector2(6, 6))
		cam.fov = q[3]; await step.call(0.6); cam.look_at_from_position(at + Vector3(q[2], 0, 0) + q[1], at + Vector3(q[2], 0.95, 0)); await step.call(0.2); await snap.call(q[0])
	for i in 4: await step.call(0.18, 2.0); cam.look_at_from_position((crew_[0] as Sim.P).pos + Vector3(1.8, 1.5, 0.9), (crew_[0] as Sim.P).pos + Vector3.UP * 0.95); await snap.call("walk_%d" % i)
	get_tree().quit()
## Looks for what must not happen: `--what` a scene, one picture a frame with a slow sideways step, see tests/blink.sh.
## clock, camera, look at, field of view, metres a second. Counts broken pixels, tests/blink.py finds spots that go dark and come back.
const BLINK := {hub = [0.36, Vector3(34, 5, 40), Vector3(-6, 3, -4), 60, 2.5], low = [0.27, Vector3(34, 4, 40), Vector3(-6, 3, -4), 60, 0.0], dusk = [0.735, Vector3(60, 4, 40), Vector3(-10, 4, 0), 55, 2.5], night = [0.93, Vector3(-40, 5, 30), Vector3(0, 3, 0), 60, 2.5], garden = [0.36, Vector3(68, 2, 48), Vector3(90, 3, 90), 65, 4.0],
	graze = [0.40, Vector3(26.5, 2.2, 40), Vector3(15, 1.5, -10), 75, 3.0], works = [0.40, Vector3(4, 7, 80), Vector3(0, 1.5, 60), 60, 0.0], stroll = [0.40, Vector3(4, 2, 74), Vector3(0, 1.5, 54), 65, 4.0], folk = [0.40, Vector3(0, 1.8, 184.5), Vector3(0, 1.0, 178), 50, 0.6], faces = [0.70, Vector3(0, 1.7, 180.6), Vector3(0, 1.45, 178), 50, 0.3], foes = [0.40, Vector3(0, 1.8, 184.5), Vector3(0, 1.0, 178), 50, 0.6]}
func _blink() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = false; cam = p.cam; var what := String(a.get("what", "hub")); var q: Array = BLINK[what]; var g := func(v: Vector3) -> Vector3: return w.terrain.at(Vector2(v.x, v.z)) + Vector3.UP * v.y
	var S := load("res://tests/sick.gd"); var sick = S.new(); var c: Compositor = w.rt.comp if w.rt.on else Compositor.new(); c.compositor_effects = c.compositor_effects + [sick]; cam.compositor = c; cam.fov = q[3]; p.pos = w.terrain.at(Vector2(0, 215)) if q[1].z > 100 else w.terrain.at(Vector2(q[1].x, q[1].z)) + Vector3.UP * 0.0; p.puppet = true
	if a.has("ink"): w.ink_quad.visible = true; w.ink.set_shader_parameter("amount", 1.0)   # with --set-post 0: the drawing without the paint
	Net.sim.clock = q[0]; w.st.clock = q[0]; w.sky.clock = q[0]; w.sky._last = -1.0; var ids := []; var who: int = 1 if what == "foes" else 0
	if what in ["folk", "faces", "foes"]: for i in 4: ids.append(w.figs.nat.spawn(who, 1.0))
	if a.has("crew"): for i in ids.size(): w.figs.wear(ids[i], Look.any(int(a.crew) + i), i)   # four strangers instead of the same pilgrim
	if a.has("speak"): for i in ids.size(): w.figs.shine(i, i / 3.0)   # with --crew: from silent on one side to loud on the other
	var n := int(a.get("frames", 40)); var side := (q[2] - q[1] as Vector3).cross(Vector3.UP).normalized(); var from: Vector3 = g.call(q[1]); var to: Vector3 = g.call(q[2]); var warm := 8
	if a.has("clocks"):   # the same view at these hours, each after the sky has had time to settle
		cam.look_at_from_position(from, to); var i := 0
		for c0 in String(a.clocks).split_floats(","):
			Net.sim.clock = c0; w.st.clock = c0; w.sky.clock = c0; w.sky._last = -1.0
			for j in ids.size(): w.figs.nat.put(ids[j], w.terrain.at(Vector2(j * 1.1 - 1.65, 178.0)), PI + (j - 1.5) * 0.35, PI, 0, 0.0, 0.0, 0, 0.0, 0.0)
			for j in 24: Net.sim.clock = c0; w.st.clock = c0; w.sky.clock = c0; await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%03d.png" % i); i += 1
		print("SHOT blink ", what); get_tree().quit(); return
	for k in n + warm:
		var s := maxf(0.0, k - warm) / 60.0 * float(a.get("speed", "1")); if a.has("day"): s = 0.0
		cam.look_at_from_position(from + side * q[4] * s, to + side * q[4] * s)
		if a.has("day"): var c0 := lerpf(0.22, 0.80, float(maxi(0, k - warm)) / n); Net.sim.clock = c0; w.st.clock = c0; w.sky.clock = c0; w.sky._last = -1.0; s = 0.0
		for i in ids.size(): var o := w.terrain.at(Vector2(i * 1.1 - 1.65, 178.0)); w.figs.nat.put(ids[i], o, PI + (i - 1.5) * 0.35 + s * (0.9 if i % 2 else 0.0), PI, [0, 0, 6, 0][i], 0.0, 0.0, [0, 1, 1, 0][i], float(i % 4 + 1) if who else 0.0, 0.0)
		await RenderingServer.frame_post_draw; var bad: int = sick.take(); if k < warm: continue
		if bad: print("SICK %s frame %d: %d pixels, one at %s" % [what, k - warm, bad, sick.spot])
		get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%03d.png" % (k - warm))
	print("SHOT blink ", what); get_tree().quit()
## `--shot clear`: how clear things are from near and far, one picture for each place and each set of options. `--only smelter_near,ground` takes just those,
## `--with "dabs=0/dabs=2,post=0.5"` the same places with other settings, sets parted by a slash.
## `--still 8` and `--walk 8` add that many pictures in a row, from the same place and going sideways: whatever flickers shows in what changes between them.
const CLEAR := [["smelter", 2.2], ["smelter", 14.0], ["refinery", 3.0], ["refinery", 40.0], ["assembler", 2.2], ["ground", 0.0], ["friend", 2.2], ["friend", 12.0], ["rock1", 3.0], ["veins", 3.0]]
func _clear() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; cam.fov = 70.0; w.sky.clock = 0.36; w.st.clock = 0.36; Net.sim.clock = 0.36; w.sky._last = -1.0; var out := String(a.out).trim_suffix(".png"); var ids := PackedInt32Array()
	for i in 3: await get_tree().process_frame
	for b: Factory.B in w.fac.machines: ids.append(b.id)
	for q in CLEAR:
		var n := "%s_%s" % [q[0], "near" if q[1] < 5.0 else "far"]; if a.has("only") and not n in String(a.only).split(","): continue
		var at := w.terrain.at(Vector2(12, 40)); var size := 1.0; var from := Vector3(0.5, 0, 0.86)
		if q[0] == "friend": p.pos = at; p.body_yaw = 0.4; size = 0.4
		elif q[0] == "ground": p.pos = at - from * 3.0
		else:
			for b: Factory.B in w.fac.all.values(): if b.type == q[0]: at = b.data.xf.origin; size = b.size; break
			for x in w.statics: if x[0] == q[0]: at = x[1].origin; size = 1.5; break
			p.pos = at - from * (size + 4.0)
		var e := at + from * (size * 0.7 + float(q[1])); e.y = maxf(w.terrain.height(e.x, e.z), at.y) + 1.7; cam.look_at_from_position(e, at + Vector3(0, 1.1 if q[0] != "ground" else 0.0, 0) - (from * 2.0 if q[0] == "ground" else Vector3.ZERO)); w.tv.update(e, 0.0)
		var k := 0
		for set_: String in String(a.get("with", "")).split("/"):
			for one in set_.split(",", false): Settings.v[one.get_slice("=", 0)] = str_to_var(one.get_slice("=", 1))
			Settings.apply(); for i in int(a.get("frames", "5")): w.builds.set_active(ids); await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [out, n, k]); print("SHOT %s %d at %d ms" % [n, k, Time.get_ticks_msec()])
			for i in int(a.get("still", "0")) + int(a.get("walk", "0")):
				if i >= int(a.get("still", "0")): cam.position += cam.basis.x * 0.05 - from * 0.03
				await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s_%d_%02d.png" % [out, n, k, i])
			k += 1
	get_tree().quit()
func _desert() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	for q in DESERT:
		if a.has("only") and not q[0] in String(a.only).split(","): continue
		var o: Vector2 = w.terrain.deeps[0]; var f := Vector2.from_angle(deg_to_rad(q[5])); if q[2] == "spice": o = Data.erg_center(0)
		if q[2] in ["ribs", "pan", "crest"]: o = _spot(q[2])
		if q[2] == "mesa": var m := _mesa(); o = Vector2(m.x, m.y); f = f.rotated(m.z)
		var e := w.terrain.at(o - f * q[4]) + Vector3.UP * float(q[3]); Net.sim.clock = q[1]; w.st.clock = q[1]; w.sky.clock = q[1]; Net.sim.storm = q[8]; w.st.storm = q[8]; w.sky.storm = q[8]; p.pos = w.terrain.at(o - f * (float(q[4]) + 6.0)); w.tv.update(e, 0.0); w.sky._last = -1.0; cam.fov = q[7]; cam.look_at_from_position(e, e + Vector3(f.x, tan(q[6]), f.y)); var best := 1e9
		for i in int(a.get("frames", 12)): Net.sim.storm = q[8]; w.st.storm = q[8]; w.sky.storm = q[8]; await RenderingServer.frame_post_draw; if i > 3: best = minf(best, RenderingServer.viewport_get_measured_render_time_gpu(vp))
		get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q[0]); print("SHOT %s gpu %.1f ms" % [q[0], best])
	get_tree().quit()
## A tree through the seconds, struck once, and someone running below it. Or the river, picture by picture. --frames N --every N --seconds before the first one.
func _grove() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; var s := Net.sim; s.clock = 0.40; w.sky.clock = 0.40; w.sky._last = -1.0; var far := 9999.0; var at := Vector2(68, 48); var g := w.garden; var i := 0
	if a.shot == "river":
		for j in range(-60, 60): for k in range(-60, 60):
			var q := Vector2(j, k) * 12.0; if w.terrain.height(q.x, q.y) > g.level - 1.2 or q.length() > far: continue
			var wet := 0; for m in 8: var e := q + Vector2.from_angle(m * PI / 4.0) * 26.0; wet += int(w.terrain.height(e.x, e.y) < g.level)
			if wet in [2, 3, 4]: far = q.length(); at = q
	p.pos = w.terrain.at(at); w.tv.update(p.pos, 0.0); g.update(p.pos, 0.0, true); var tree := Vector3.INF
	for f in g.trees.values(): for x in f.xf: if x[0] == a.get("tree", "olive") and x[1].origin.distance_to(p.pos) < tree.distance_to(p.pos): tree = x[1].origin
	var v := nat_flow(g, at); var eye := (w.terrain.at(at - v * 20.0) + Vector3.UP * 3.0) if a.shot == "river" else tree + Vector3(6.5, 1.7, 7.5) * float(a.get("near", 1.0)); var to := (Vector3(at.x, g.level, at.y) + Vector3(v.x, 0, v.y) * 16.0) if a.shot == "river" else tree + Vector3.UP * 2.6
	eye.y = maxf(eye.y, maxf(w.terrain.height(eye.x, eye.z), g.level) + 1.7); w.tv.update(eye, 0.0); g.update(eye, 0.0, true); cam.fov = 62.0; cam.look_at_from_position(eye, to); p.pos = tree + Vector3(-4, 0, 1)
	for k in int(float(a.get("seconds", 20)) * 5.0): g.loose.step(0.2, eye.snappedf(8.0), 0.0, PackedVector4Array(), g.nat, 0.6)
	print("LEAVES %d tree %s, %d tremble" % [g.loose.lying(), tree, g.loose.shake(tree, 9.0, 0.1)]); var every := int(a.get("every", 3))
	for k in int(a.get("frames", 36)):
		cam.look_at_from_position(eye, to); if k == 12 and a.shot == "grove": g.shake(tree, 10.0, 1.0)
		await RenderingServer.frame_post_draw
		if k % every == 0: get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%02d.png" % i); i += 1
	print("SHOT grove"); get_tree().quit()
## `--shot levels`: one tree after the other from far to near, always as large in the picture, to see what is left out at which distance. `--trees olive,cypress`,
## `--dists 300,90,20`, `--wide` keeps the lens as it is, so that they come nearer as they do for a player.
func _levels() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = false; cam = p.cam; var s := Net.sim; s.clock = 0.40; w.sky.clock = 0.40; w.sky._last = -1.0; var g := w.garden; var out := String(a.out).trim_suffix(".png")
	p.pos = w.terrain.at(Vector2(68, 48)); g.update(p.pos, 0.0, true); var at := {}; var from := p.pos
	for f in g.trees.values(): for x in f.xf: if x[1].origin.distance_to(from) < (at[x[0]] as Vector3).distance_to(from) if at.has(x[0]) else true: at[x[0]] = x[1].origin
	for n: String in String(a.get("trees", "olive,cypress,pomegranate")).split(","):
		if not at.has(n): print("SHOT levels: no ", n); continue
		for q in String(a.get("dists", "300,150,90,60,48,30")).split(","):
			var d := float(q); var spot: Vector3 = at[n]; var best := Vector3.INF
			for i in 24:   # from where nothing stands between
				var e := spot + Vector3(d, 0, 0).rotated(Vector3.UP, i * TAU / 24.0); e.y = maxf(w.terrain.height(e.x, e.z), g.level) + float(a.get("high", 7.0)); if not best.is_finite() or e.y > best.y + 0.5: best = e
			cam.fov = 62.0 if a.has("wide") else rad_to_deg(2.0 * atan(8.0 / d)); w.tv.update(best, 0.0)
			for i in 8: cam.look_at_from_position(best, spot + Vector3.UP * 4.5); p.pos = best; g.update(w.middle(), 0.0, true); RenderingServer.render_loop_enabled = i > 4; await get_tree().process_frame
			@warning_ignore("integer_division")
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s_%03d.png" % [out, n, int(d)]); print("SHOT levels %s %d m, %d thousand triangles, %d draws" % [n, int(d), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
			if a.has("census"): await _census(); return
	get_tree().quit()
## `--shot seasons`: the same two views, the hub and a shore under rock, in each time of the year. `--only winter,none` takes some, `none` is the
## garden without one, and `night` adds a winter night. `--eye x,y,z,x,y,z` another first view.
func _seasons() -> void:
	var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; var g := w.garden; var out := String(a.out).trim_suffix(".png"); var only: PackedStringArray = String(a.get("only", "spring,summer,autumn,winter")).split(",")
	var at := Vector2(68, 48); var best := 1e9
	for j in range(-50, 50): for k in range(-50, 50):
		var q := Vector2(j, k) * 12.0; if q.length() > 600.0 or w.terrain.height(q.x, q.y) > g.level - 1.2: continue
		var wet := 0; var rock := 0; for m in 8: var d := Vector2.from_angle(m * PI / 4.0); wet += int(w.terrain.height(q.x + d.x * 24.0, q.y + d.y * 24.0) < g.level); rock += int(w.terrain.is_rock(q.x + d.x * 45.0, q.y + d.y * 45.0))
		if wet >= 1 and wet <= 4 and q.length() - 90.0 * mini(rock, 3) < best: best = q.length() - 90.0 * mini(rock, 3); at = q
	var stone := Vector2.ZERO; for m in 16: var q := at + Vector2.from_angle(m * PI / 8.0) * 45.0; if w.terrain.is_rock(q.x, q.y): stone = q; break
	var back := (at - stone).normalized() if stone != Vector2.ZERO else Vector2(1, 0); var shore := at + back * 30.0
	var views := [[Vector3(30, 11, 36), Vector3(-4, 3, -4)], [w.terrain.at(shore) + Vector3.UP * 7.0, w.terrain.at(at - back * 14.0) + Vector3.UP * 1.0]]; views[1][0].y = maxf(views[1][0].y, g.level + 6.0)
	if a.has("eye"): var v: PackedStringArray = String(a.eye).split(","); views[0] = [Vector3(float(v[0]), float(v[1]), float(v[2])), Vector3(float(v[3]), float(v[4]), float(v[5]))]
	var rows := []; for n in only: rows.append([n, 0.40])
	if "night" in only: rows[only.find("night")] = ["night", 0.93]
	for row: Array in rows:
		var n: String = row[0]; var i := ["spring", "summer", "autumn", "winter", "night"].find(n); var year := Vector4.ZERO; if i >= 0: year[mini(i, 3)] = 1.0
		s.clock = row[1]; w.sky.clock = row[1]; w.sky._last = -1.0; w.season_look(year)
		for v in views.size():
			var eye: Vector3 = views[v][0]; var to: Vector3 = views[v][1]; p.pos = w.terrain.at(Vector2(to.x, to.z)) if v == 1 else Vector3(-6, w.terrain.height(-6, 40), 40)
			w.tv.update(eye, 0.0); g.update(eye, 0.0, true); cam.fov = 62.0; cam.look_at_from_position(eye, to); await get_tree().process_frame
			for k in 100: g.loose.step(0.2, eye.snappedf(8.0), 0.0, PackedVector4Array(), g.nat, 0.6)
			RenderingServer.render_loop_enabled = false; var drawn := int(a.get("warm", 12))   # only the last few are drawn, or software Vulkan takes all day
			for k in drawn: RenderingServer.render_loop_enabled = k >= drawn - 4; cam.look_at_from_position(eye, to); await get_tree().process_frame
			@warning_ignore("integer_division")
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s%s.png" % [out, n, ["", "_water"][v]]); print("SHOT %s %d %d s" % [n, v, Time.get_ticks_msec() / 1000])
	print("SHOT seasons"); get_tree().quit()
## Even ground with nothing on it, room for a farm of 26 by 18 tiles. Its middle is 4, 4 from there.
static func _meadow(s: Sim) -> Vector2i:
	var best := Vector2i.ZERO; var low := INF
	for i in 900:
		var q := Vector2i((Vector2.from_angle(i * 2.4) * (24.0 + i * 0.08)).round()); var lowest := INF; var b := -INF; var free := true
		for y in range(-5, 14, 3): for x in range(-10, 19, 3): var h := s.terrain.height((q.x + x) * 2.0, (q.y + y) * 2.0); lowest = minf(lowest, h); b = maxf(b, h); free = free and s.fac.can_place("silo", q + Vector2i(x, y)) == ""
		if free and b - lowest < low: low = b - lowest; best = q
	return best
## `--shot farm`: fields, vines, hives and a flock at work, and a feast. `--only all,crops,bees,table,eyes,feast` takes some of the pictures, `--bare` clears the table, `--eye x,y,z,x,y,z` in metres from the middle of the table another look.
func _farm() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; p.control = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; var b: Factory.B = w.fac.of("table")[0]; var o := Vector3(b.center().x, w.builds.base_y("table", b.pos), b.center().y); var out := String(a.out).trim_suffix(".png")
	s.clock = float(a.get("clock", "0.38")); w.sky.clock = s.clock; w.sky._last = -1.0; for q: Sim.P in s.players.values(): if q.peer != w.my_id: w.looks[q.peer] = q.guise; w.ents.dress(q.peer)
	var put := func() -> void: for i in 3: var q: Sim.P = s.players[2 + i]; q.pos = o + Vector3([-1.38, 0.46, 1.38][i], 0.06, [-1.18, -1.18, 1.18][i]); q.yaw = PI if i < 2 else 0.0; q.anim = Figures.SIT; q.stamp = s.time
	var mow := func() -> void: var f: Factory.B = s.fac.of("field")[0]; f.out = {}; s.fac.nat.set_mstate(f.id, PackedFloat32Array([1.0, 0.1, 0.0, 0.0, 0.0]))   # one was cut a while ago
	if a.has("bare"): s.parts.farm.tables.clear()
	p.pos = w.terrain.at(Vector2(o.x - 4.0, o.z + 3.0)); p.body_yaw = -0.9; put.call(); await _friends(3.0)
	var views := {all = [Vector3(1.5, 6.4, 13), Vector3(-1.5, 0.6, -5), 68], crops = [Vector3(-14, 3.2, 8), Vector3(-9, 0.6, -2), 55], bees = [Vector3(9.5, 2.2, -5), Vector3(5, 1.2, -11), 55], table = [Vector3(3.6, 2.6, 4.6), Vector3(0, 0.7, 0), 50], fold = [Vector3(6, 4.5, 0), Vector3(15, 0.4, -13), 55], oven = [Vector3(-9, 2.6, -4.2), Vector3(-11, 1.6, -13), 55]}
	var u := String(a.get("eye", "")).split_floats(","); if u.size() == 6: views = {all = [Vector3(u[0], u[1], u[2]), Vector3(u[3], u[4], u[5]), 55]}
	for n: String in views.keys() + ["eyes", "eat"]:
		if a.has("only") and not n in String(a.only).split(","): continue
		if n in ["eyes", "eat"]: var f: Factory.B = w.fac.of("field")[1] if n == "eyes" else b; w.hud.visible = true; p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = w.terrain.at(f.center() + Vector2(0.4, f.size + 1.4)); p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = -0.35
		else: cam.fov = views[n][2]; var e: Vector3 = o + views[n][0]; e.y = maxf(e.y, w.terrain.height(e.x, e.z) + 1.4); cam.look_at_from_position(e, o + views[n][1])
		put.call(); mow.call(); await _friends(1.2); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out if n == "all" else out + "_%s.png" % n); print("SHOT farm ", n, "  ", p.target.get("text", ""))
	get_tree().quit()
## `--shot fishing`: friends at a bank, one with a line out, one throwing a net, `eyes`: the same bank as you see it, `under`: from below. `river`: a net from bank to bank, `boat`, `great`, `jetty`. --only bank,eyes
func _fishing() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; w.hud.visible = false; p.control = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; var f: Feature = w.feature("fish"); var out := String(a.out).trim_suffix(".png"); s.techs.fishing = true; s.parts.land.fix(1.0); w.feature("land").nat.fill(s.parts.land.nat.bytes())
	var best := 0; var most := -INF; for i in f.nat.len(): var q: Vector2 = f.nat.at(i); var v: float = -absf(f.nat.lies(i).y - 5.5) - q.length() * 0.004; if v > most and q.length() > 90.0: most = v; best = i
	var c: Vector2 = f.nat.at(best); var g: float = w.terrain.level; var way := Vector2.ZERO; var near := INF   # to the nearest bank
	for k in 48:
		var d := Vector2.from_angle(k * TAU / 48.0); var r := 1.0; while r < 30.0 and w.terrain.wet(c.x + d.x * r, c.y + d.y * r): r += 0.5
		if r < near: near = r; way = d
	var side := way.orthogonal(); var on_ := func(x: float, y: float) -> Vector3: return w.terrain.at(c + way * (near + y) + side * x)
	s.clock = float(a.get("clock", "0.40")); w.st.clock = s.clock; w.sky.clock = s.clock; w.sky._last = -1.0; var friends: Array = [2, 3].map(func(i): return s.players[i]); for q in friends: w.looks[q.peer] = q.guise; w.ents.dress(q.peer)
	var o := Vector3(c.x, g, c.y); var stand := func() -> void:
		if friends[0].on: for q: Sim.P in friends: q.anim = Figures.SIT; q.stamp = s.time   # they are in a boat
		if friends[0].on: return
		for i in 2: var q: Sim.P = friends[i]; q.pos = on_.call([-1.6, 2.4][i], 0.7); var d := o - q.pos; q.yaw = atan2(-d.x, -d.z); q.anim = 0; q.stamp = s.time
		f.lines = {friends[0].peer: [f.nat.cell(best), c + side * -1.5]}
	p.pos = on_.call(6.0, 9.0); w.tv.update(o, 0.0); w.garden.update(o, 0.0, true); stand.call(); await _friends(2.0)
	var seine := _seine(s, c)
	for n: String in ["bank", "under", "eyes", "river", "boat", "great", "jetty"]:
		if a.has("only") and not n in String(a.only).split(","): continue
		if n == "bank": cam.fov = 58; cam.look_at_from_position(on_.call(8.5, 2.4) + Vector3.UP * 2.6, o + Vector3(way.x, 0.2, way.y) * 1.2); f._throw(friends[1].peer, c + side * 1.0, func() -> void: pass)
		if n == "under": var e := o + Vector3(way.x, 0, way.y) * -1.8; e.y = maxf(g - 1.3, w.terrain.height(e.x, e.z) + 0.3); cam.fov = 70; cam.look_at_from_position(e, o + Vector3(way.x, -0.4, way.y) * 1.5)
		if n == "boat" and not await _rowed(s, friends, f.nat): continue
		if n == "great" and not await _rowed(s, friends, f.nat, true): continue
		if n == "jetty" and not await _jetty(s, c): continue
		if n == "river":
			if seine == null: continue
			var u := Fish.span(w.terrain, seine.pos, seine.rot); var f3 := Vector3(Factory.DIRS[seine.rot].x, 0, Factory.DIRS[seine.rot].y); var at := Vector3(seine.center().x, g, seine.center().y); var r3 := f3.cross(Vector3.UP); cam.fov = 58
			cam.look_at_from_position(at - f3 * 6.0 - r3 * 10.0 + Vector3.UP * 7.5, at + f3 * u.y * 0.4 + Vector3.UP * 0.3)
		if n == "eyes": w.hud.visible = true; p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pos = on_.call(0.4, 0.5); p.yaw = atan2(way.x, way.y); p.body_yaw = p.yaw; p.pitch = -0.32
		var t0 := t; while t - t0 < 0.45: stand.call(); await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, n]); print("SHOT fishing ", n, "  ", p.target.get("text", ""))
		if n == "eyes": w.hud.visible = false; p.control = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0
	get_tree().quit()
## Two friends in a boat in the deep, one of them with a line out. `great`: beside the great fish, as it leaps.
func _rowed(s: Sim, friends: Array, nat: NativeFish, great := false) -> bool:
	for i in nat.len():
		if not (NativeFish.great(nat.cell(i)) if great else NativeFish.deep(nat.cell(i))): continue
		var q: Vector2 = nat.at(i); var e := s.spawn("boat", q + Vector2(5.0, 1.0)); e.maxhp = 100; e.hp = 100; e.state = "idle"; e.y = s.terrain.level; e.yaw = 0.7; e.driver = friends[1].peer; friends[1].vehicle = e.id; friends[1].steer = Vector3(e.pos.x, e.y, e.pos.y); friends[1].steer_yaw = e.yaw; friends[1].pos = Vector3(e.pos.x, e.y, e.pos.y); s.seats.hold(friends[0], e.id, 1)
		w.feature("fish").lines = {friends[0].peer: [nat.cell(i), q]}; var o := Vector3(e.pos.x, e.y, e.pos.y); w.tv.update(o, 0.0); w.garden.update(o, 0.0, true); await _friends(1.0); cam.fov = 52; for q_: Sim.P in friends: q_.anim = Figures.SIT
		cam.look_at_from_position(o + Vector3(5.4, 2.4, -2.6), o + Vector3(-0.8, 0.4, -0.2))
		if great: var g: Feature = w.feature("fish"); cam.fov = 60; cam.look_at_from_position(o + Vector3(4.6, 3.0, 6.0), Vector3(q.x, o.y + 0.8, q.y)); g._breach = 0.0; var t0 := t; while t - t0 < 0.35: await get_tree().process_frame
		return true
	return false
## A jetty with a boat before it.
func _jetty(s: Sim, c: Vector2) -> bool:
	for k in 4000:
		var tile := Factory.tile(Vector3(c.x, 0, c.y)) + Vector2i(Vector2.from_angle(k * 2.4) * sqrt(k) * 0.6)
		for r in 4:
			if s.fac.can_place("jetty", tile, r) != "": continue
			var b := s.fac.add("jetty", tile, r); w.placed([b.id, "jetty", tile, r, b.hp, "", ""], false); var at := Boats.slip(s.terrain, tile, r); var e := s.spawn("boat", at); e.maxhp = 100; e.hp = 100; e.state = "idle"; e.y = s.terrain.level; e.yaw = Boats._along(b)
			var o := Vector3(b.center().x, e.y, b.center().y); var d := Vector3(Factory.DIRS[r].x, 0, Factory.DIRS[r].y); w.tv.update(o, 0.0); w.garden.update(o, 0.0, true); await _friends(1.0); cam.fov = 52; cam.look_at_from_position(o + d * 3.0 + d.cross(Vector3.UP) * 11.5 + Vector3.UP * 5.2, o + d * 3.2 + Vector3.UP * 0.4); return true
	return false
## A net from bank to bank where the water is about 20 m wide, as near to `c` as there is such a place.
func _seine(s: Sim, c: Vector2) -> Factory.B:
	var best := []; var least := INF
	for x in range(-60, 61): for y in range(-60, 61):
		var tile := Factory.tile(Vector3(c.x, 0, c.y)) + Vector2i(x, y); if (x + y) % 2: continue
		for r in 4:
			if s.fac.can_place("seine", tile, r) != "": continue
			var u := Fish.span(s.terrain, tile, r); var v := absf(u.y - u.x - 18.0) + Vector2(x, y).length() * 0.05; if v < least: least = v; best = [tile, r]
	if best.is_empty(): return null
	var b := s.fac.add("seine", best[0], best[1]); b.out = {fish = 12}; w.placed([b.id, "seine", b.pos, b.rot, b.hp, "", ""], false); return b
## `--shot glide`: you walk and look around, always the same way. Once as it is and once with --set-gen 1, 2 or 3, at --fixed-fps 60, and tests/between.py
## tells how near the made pictures come to the drawn ones. --fast: how quickly you look around. --own: from behind. --toggle: switched to and fro first.
func _glide() -> void:
	var p := w.player; w.hud.visible = o_hud(); Settings.v.eyes = not a.has("own"); p.view.first_person = Settings.v.eyes; p.pos = w.terrain.at(Vector2(-6, 196)); p.yaw = 0.35; p.pitch = -0.08; p.body_yaw = p.yaw; var warm := int(a.get("warm", 36)); var fast := float(a.get("fast", 1.0)); var k := 0
	for q in [[Vector2(2, 176), 2.4], [Vector2(-3, 172), 0.6]]: w.figs.nat.put(w.figs.nat.spawn(1, 1.0), w.terrain.at(q[0]), q[1], q[1], 0, 0.0, 0.0, 0, 0.0, 0.0)
	w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true)
	p.guide = func(dt: float) -> void: var v := p.fwd() * 5.0 * dt; p.pos = w.terrain.at(Vector2(p.pos.x + v.x, p.pos.z + v.z)); p.ground_speed = 5.0; p.vel = v / maxf(dt, 0.001)
	var took := [[], []]; var gpu := func(v: Viewport) -> float: return RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())
	for v: Viewport in [get_viewport(), Settings.scene]: if v: RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
	while k < warm + int(a.get("frames", 12)):
		if a.has("toggle") and k > 3 and k % 3 == 0 and k < warm - 3: Settings.v.gen = (Settings.v.gen + 1) % 4; Settings.apply()
		await get_tree().process_frame; if k >= warm - 24: p.yaw += sin((k - warm + 24) * 0.05) * 0.022 * fast; p.pitch += cos(k * 0.04) * 0.004 * fast
		var made: bool = w.between.n > 1 and not w.between.fresh; await RenderingServer.frame_post_draw; if k >= warm - 8: took[int(made)].append([gpu.call(get_viewport()), Settings.world_ms])
		if k >= warm: get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%02d%s.png" % [k - warm, "" if w.between.fresh or w.between.n < 2 else "m"])
		k += 1
	for i in 2:
		if took[i].is_empty(): continue
		@warning_ignore("integer_division")
		var m := func(j: int) -> float: var l: Array = took[i].map(func(x): return x[j]); l.sort(); return l[l.size() / 2]
		print("GLIDE %s: window %.1f ms, world %.1f ms" % [["drawn", "made"][i], m.call(0), m.call(1)])
	print("SHOT glide"); get_tree().quit()
## `--shot depths`: in the deepest lake near home. Each row is one picture: clock, eye and what it looks at, both from the middle of the lake and the heights from its surface,
## degrees seen, and per friend: from where, which way, metres a second. --only up,bed. --look x,y,z,x,y,z for another look at it, --frames 3 for more of each, --deep: that lake by its place.
const DEPTHS := {
	day = [0.38, Vector3(0, -2.6, 0), Vector3(7, -3.4, 5), 68, []], up = [0.42, Vector3(0, -3.2, 0), Vector3(2.4, 0, 1.6), 74, [[Vector3(-0.4, -1.9, 0.6), Vector3(1, 0, 0.1), 2.6]]], high = [0.40, Vector3(0, -0.7, 0), Vector3(7, 0.6, 5), 68, []],
	bed = [0.38, Vector3(0, -3.0, 0), Vector3(6, -4.2, 4), 62, [[Vector3(4.2, -3.6, 1.6), Vector3(0.4, -0.10, 0.9), 2.4], [Vector3(3.0, -4.4, 4.6), Vector3(0.95, 0.05, -0.2), 3.2]]], dash = [0.38, Vector3(0, -2.4, 0), Vector3(6, -3.0, 4), 62, [[Vector3(5.0, -3.6, 1.0), Vector3(-0.3, -0.05, 1.0), 8.5]]],
	night = [0.93, Vector3(0, -2.2, 0), Vector3(6, -2.4, 4), 66, [[Vector3(4.2, -3.2, 1.6), Vector3(0.3, 0.0, 0.9), 2.4]]], moon = [0.93, Vector3(0, -3.0, 0), Vector3(-2.2, 0, -2.4), 74, []], dusk = [0.735, Vector3(0, -2.4, 0), Vector3(-6, -1.4, 4), 66, []],
	blood = [0.40, Vector3(0, -2.6, 0), Vector3(6, -2.4, 4), 66, [[Vector3(3.6, -3.4, 1.6), Vector3(0.3, 0.0, 0.9), 2.4]]], blood_up = [0.40, Vector3(0, -3.0, 0), Vector3(2.0, 0, 1.6), 74, []],
	above = [0.38, Vector3(-2.0, 1.3, -1.6), Vector3(2.4, -1.0, 2.0), 62, [[Vector3(0.6, -2.5, 1.2), Vector3(0.9, 0.0, -0.3), 2.4], [Vector3(3.0, -3.4, 1.0), Vector3(0.2, 0.0, 0.9), 2.4]]], over = [0.38, Vector3(4.0, 4.0, -3.0), Vector3(-0.6, -1.0, 1.4), 62, [[Vector3(0.0, -2.3, 1.4), Vector3(0.9, 0.0, -0.3), 2.4], [Vector3(2.4, -3.4, 0.8), Vector3(0.2, 0.0, 0.9), 2.4]]],
	skim = [0.38, Vector3(0, 0.10, 0), Vector3(6, -0.1, 4), 68, []], dip = [0.38, Vector3(0, -0.10, 0), Vector3(6, -0.25, 4), 68, []], shore = [0.38, Vector3.INF, Vector3.INF, 68, []]}
func _depths() -> void:
	var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; cam.near = 0.05; var g: float = w.terrain.level; var at := Vector2.ZERO; var best := -1e9; var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false)
	for i in range(-75, 76): for j in range(-75, 76):
		var q := Vector2(i, j) * 8.0; if g - w.terrain.height(q.x, q.y) < 4.5: continue
		var low := 99.0; for m in 8: var e := q + Vector2.from_angle(m * PI / 4.0) * 9.0; low = minf(low, g - w.terrain.height(e.x, e.y))
		var v := low - q.length() * 0.004; if v > best: best = v; at = q
	if a.has("deep"): var q := String(a.deep).split_floats(","); at = Vector2(q[0], q[1])
	print("LAKE ", at, " ", snappedf(g - w.terrain.height(at.x, at.y), 0.1)); var o := Vector3(at.x, g, at.y); p.pos = w.terrain.at(at + Vector2(0, 60)); var bank := at; while w.terrain.height(bank.x, bank.y) < g and bank.distance_to(at) < 90.0: bank += Vector2(0.5, 0.0)
	var friends: Array = [2, 3, 4, 5].map(func(i): return s.players[i]); for q in friends: w.looks[q.peer] = q.guise; q.pos = w.terrain.at(at + Vector2(0, 70)); q.stamp = s.time
	w.tv.update(o, 0.0); w.garden.update(o, 0.0, true); cam.look_at_from_position(o + Vector3(2, 3, 2), o); await _friends(0.6); var glass := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(glass, true)
	for n: String in DEPTHS:
		if only and not n in only: continue
		var q: Array = DEPTHS[n]; var eye: Vector3 = o + q[1]; var to: Vector3 = o + q[2]; if n == "shore": eye = Vector3(bank.x - 5.0, g - 1.0, bank.y); to = Vector3(bank.x + 1.0, g - 0.7, bank.y + 1.0); eye.y = maxf(eye.y, w.terrain.height(eye.x, eye.z) + 0.4)
		if a.has("look"): var u := String(a.look).split_floats(","); eye = o + Vector3(u[0], u[1], u[2]); to = o + Vector3(u[3], u[4], u[5])
		var red := n.begins_with("blood"); if red and not w.feature("plagues").here("blood"): s.level = maxi(s.level, Data.PLAGUE.level); s.parts.plagues.begin("blood"); w.feature("plagues").state(s.parts.plagues.state()); w.feature("plagues").view.settle()
		elif not red and w.feature("plagues").here("blood"): s.parts.plagues.finish(false); w.feature("plagues").state(s.parts.plagues.state()); w.feature("plagues").view._red = 0.0; w.feature("plagues").view._wet(0.0)
		s.clock = q[0]; w.st.clock = q[0]; w.sky.clock = q[0]; w.sky._last = -1.0; cam.fov = q[3]; cam.look_at_from_position(eye, to); var t0 := t
		while t - t0 < 2.4:
			for i in friends.size():
				var f: Sim.P = friends[i]; f.stamp = s.time; if i >= q[4].size(): f.pos = w.terrain.at(at + Vector2(i * 2, 70)); f.anim = 0; continue
				var r: Array = q[4][i]; var d := (r[1] as Vector3).normalized(); f.pos = o + r[0] + d * r[2] * (t - t0 - 2.1); f.yaw = atan2(-d.x, -d.z); f.look = f.yaw; f.pitch = asin(d.y); f.anim = Figures.SWIM; f.moving = true
			RenderingServer.render_loop_enabled = t - t0 > (1.4 if n == "dash" else 2.15); await get_tree().process_frame
		var ms := []; for k in int(a.get("frames", 1)): await RenderingServer.frame_post_draw; ms.append(RenderingServer.viewport_get_measured_render_time_gpu(glass)); get_viewport().get_texture().get_image().save_png("%s_%s%s.png" % [out, n, "" if k == 0 else str(k)])
		@warning_ignore("integer_division")
		ms.sort(); print("SHOT depths %s under %.2f, %d draws, gpu %.1f ms" % [n, w.depths.under, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), ms[ms.size() / 2]])
	get_tree().quit()
## `--shot bow`: a giant comes through the wood, a picture at every step. --what harvester|leviathan|behemoth, --frames N, --step metres.
func _bow() -> void:
	var p := w.player; p.control = false; p.camera_owned = false; w.hud.visible = o_hud(); cam = p.cam; var s := Net.sim; s.clock = 0.40; w.sky.clock = 0.40; w.sky._last = -1.0; var g := w.garden; var what := String(a.get("what", "harvester")); var best := Vector3.INF; var most := 0
	for j in range(-6, 7): for i in range(-6, 7):   # where the wood is thickest
		var q := Vector2(i, j) * 45.0; if q.length() < 90.0 or w.terrain.height(q.x, q.y) < g.level + 1.0: continue
		var n := 0; for v in g.nat.field(4, floori(q.x / 64.0), floori(q.y / 64.0), 64.0, 1.0, null): if v is PackedFloat32Array: n += v.size() / 12
		if n > most: most = n; best = w.terrain.at((Vector2(floori(q.x / 64.0), floori(q.y / 64.0)) + Vector2(0.5, 0.5)) * 64.0)
	var big: float = Garden.GIANT[what].x; var from := Vector2(best.x, best.z) + Vector2(0, big * 2.0 + 20.0); var e := s.spawn("harvester", from, "" if what == "harvester" else what); e.yaw = 0.0
	var eye := best + Vector3(big * 1.5 + 13.0, 0, -big * 0.6 - 9.0) * float(a.get("near", 1.0)); eye.y = w.terrain.height(eye.x, eye.z) + 8.0 + big * 0.7; p.pos = w.terrain.at(Vector2(eye.x, eye.z)); w.tv.update(eye, 0.0); g.update(eye, 0.0, true); cam.fov = 64.0; cam.look_at_from_position(eye, best + Vector3.UP * (1.0 + big * 0.2)); print("BOW %d trees" % most)
	for k in int(a.get("frames", 6)):
		e.pos = from - Vector2(0, float(a.get("step", 12)) * k);
		for m in 3: await RenderingServer.frame_post_draw
		for v in w.ents.view.values(): if v.id == e.id: v.pos = e.pos; v.srv = e.pos
		for m in 2: cam.look_at_from_position(eye, best + Vector3.UP * (1.0 + big * 0.2)); await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%02d.png" % k)
	print("SHOT bow"); get_tree().quit()
func nat_flow(g: Garden, at: Vector2) -> Vector2:
	var q: Vector2 = g.nat.stream_at(at); return q.normalized() if q.length() > 0.05 else Vector2(0.83, 0.56)
## One blow against knights, picture by picture: --act light|heavy, --third for the view over the shoulder, --every N.
func _duel() -> void:
	var p := w.player; p.control = false; w.hud.visible = o_hud(); p.view.first_person = not a.has("third"); p.view.own_blend = float(p.view.first_person); p.weapon = 1; p.pos = w.terrain.at(Vector2(68, 48)); p.yaw = -1.6; p.body_yaw = -1.6; p.pitch = -0.06; p.view.dist = 3.4; var s := Net.sim; s.clock = 0.42; w.sky.clock = 0.42
	var f := Vector2(-sin(p.yaw), -cos(p.yaw)); var r := Vector2(f.y, -f.x); var i := 0
	for q in [["raider", 2.3, 0.1], ["champion", 5.0, -1.9], ["raider", 5.6, 1.8], ["duelist", 8.0, 0.6]]: var e := s.spawn("enemy", p.p2() + f * q[1] + r * q[2], q[0]); e.house = 1; e.hp = 20.0 if q[1] < 3.0 and a.has("kill") else 9999.0; e.maxhp = maxf(e.hp, 100.0); e.yaw = p.yaw + PI
	for k in 26: await get_tree().process_frame; if a.has("clock"): print("T %d %d ms" % [k, Time.get_ticks_msec()])
	p.blade.attack(a.get("act", "heavy") == "heavy"); var every := int(a.get("every", 2))
	for k in int(a.get("frames", 24)):
		await RenderingServer.frame_post_draw
		if k % every == 0: get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%02d.png" % i); i += 1
	print("SHOT duel"); get_tree().quit()
## Where one of the things that lie about is: the nearest bones, a bush, or a crest that sand blows off.
func _spot(k: String) -> Vector2:
	var best := Vector2(300, 0); var near := 1e9
	for l in w.tv.lying:
		if l[3] != {ribs = 2, pan = 1, crest = 3}[k]: continue
		for i in l[1]: var p: Vector3 = l[4] + l[0].get_instance_transform(i).origin; var r: float = absf(p.length() - 330.0) + (0.0 if k != "pan" or w.terrain.normal(p.x, p.z).y > 0.995 and not w.terrain.is_rock(p.x + 9, p.z) and not w.terrain.is_rock(p.x - 9, p.z) and not w.terrain.is_rock(p.x, p.z + 9) and not w.terrain.is_rock(p.x, p.z - 9) else 1000.0); if r < near: near = r; best = Vector2(p.x, p.z)
	return best
## The nearest tall cliff that faces open sand. x, y: its foot, z: the way into it.
func _mesa() -> Vector3:
	var best := Vector3(0, 300, 0); var top := 0.0
	for i in 72:
		var f := Vector2.from_angle(i * TAU / 72.0)
		for d in range(230, 640, 4):
			var c := f * float(d); if not w.terrain.is_rock(c.x, c.y): continue
			var free := true; for k in range(8, 240, 8): var b := c - f * float(k); free = free and not w.terrain.is_rock(b.x, b.y) or d - k < 170
			var u := c + f * 34.0; var h := w.terrain.height(u.x, u.y) - w.terrain.height(c.x, c.y); if free and h > top: top = h; best = Vector3(c.x, c.y, f.angle())
			break
	return best
## `--shot beasts`: all eight kinds on a meadow, half of them walking, as somebody sees them. More with `--only`: far from 20 m away among flowers, where the small ones keep out of them, `lawn` the same on open grass, side and front in line,
## `run`, `slope` across a hill, `steps` six moments of one walk. `beasts_night` the lion among lambs, `naming` the field open over a hart.
func _beasts() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var f := w.feature("beasts"); var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false); s.worm_cd = 1e9; s.raid_t = 1e9; Net.swift.disconnect(w._swift); p.control = false; p.puppet = true
	var c := Vector2(float(a.get("x", "60")), float(a.get("z", "215"))); var names := {lamb = "Kevin", hart = "Bucky", fox = "Ruth", hare = "Obadiah", dove = "Peace", raven = "Elijah", ass = "Balaam", lion = "Gerald"}
	f.given = {}; if a.shot != "naming": for k in names: f.given[k] = [names[k], "Asher", 2]
	var play := func(l: Array, sec: float) -> void:
		var from := t; var last := -1.0; f.view = NativeHerdView.new(); f.view.level = w.garden.level
		while t - from < sec:
			if t - from - last >= 0.099: last = t - from; f.swift(Stage.beasts(t - from, l))
			RenderingServer.render_loop_enabled = t - from > sec - 0.2; await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
	var snap := func(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + ("_" + n if n else "") + ".png"); print("SHOT ", a.shot, " ", n)
	var look := func(eye: Vector2, up: float, to: Vector2, high: float, lens: float) -> void: p.pos = w.terrain.at(eye + (eye - to).normalized() * 5.0); p.camera_owned = false; w.hud.visible = false; cam.fov = lens; w.tv.update(p.pos, 0.0); w.garden.update(p.pos, 0.0, true); cam.look_at_from_position(w.terrain.at(eye) + Vector3.UP * up, w.terrain.at(to) + Vector3.UP * high)
	var row := func(yaw: float, gait: int, v: float, gap: float, deep: float, at: Vector2) -> Array: return Beasts.KINDS.map(func(k): var i := Beasts.KINDS.find(k); return [k, at + Vector2((i - 3.5) * gap, deep), yaw, 5 if gait == 3 and k in ["dove", "raven"] else gait, v * Data.BEASTS[k].run / 9.0 if gait == 3 else v, 1.6 if gait == 3 and k in ["dove", "raven"] else 0.0])
	var want := func(n: String) -> bool: return only.is_empty() or n in only
	if a.shot == "naming":
		var one := [["hart", c + Vector2(0.3, -4.2), 0.9, 0, 0.0, 0.0]]; look.call(c, 1.66, c + Vector2(0.3, -4.2), 0.95, 62.0); await play.call(one, 1.5); w.hud.visible = true; f._open("hart"); f._left = 31.0; await play.call(one, 0.8); f.open_ = true; await snap.call(""); get_tree().quit(); return
	var clear := func(q: Vector2, r: float) -> bool: return range(16).all(func(i): return not NativeHerd.flowers(q + Vector2.from_angle(i * TAU / 8.0) * r * (1.0 if i < 8 else 0.5)) and not w.terrain.is_rock(q.x, q.y))
	var lawn := func(q: Vector2, r: float) -> Vector2:
		for i in 900: var o := q + Vector2.from_angle(i * 2.4) * sqrt(i) * 1.2; if clear.call(o, r): return o
		return q
	if a.shot == "beasts_night":
		c = lawn.call(c, 6.0) + Vector2(-4, 6)
		s.clock = float(a.get("clock", "0.93")); w.st.clock = s.clock; w.sky.clock = s.clock; look.call(c, 1.5, c + Vector2(0, -5), 0.35, 42.0); await play.call([["lion", c + Vector2(-0.4, -5.4), 2.2, 4, 0.0, 0.0], ["lamb", c + Vector2(1.2, -4.6), 2.7, 4, 0.0, 0.0], ["lamb", c + Vector2(-1.7, -4.3), 3.6, 4, 0.0, 0.0], ["lamb", c + Vector2(2.0, -6.3), 1.2, 4, 0.0, 0.0], ["ass", c + Vector2(3.4, -8.0), 0.6, 0, 0.0, 0.0], ["dove", c + Vector2(0.4, -3.6), 2.5, 0, 0.0, 0.0]], 1.6); await snap.call(""); get_tree().quit(); return
	var herd := [["lion", c + Vector2(-4.6, -9.0), 2.5, 0, 0.0, 0.0], ["hart", c + Vector2(3.6, -10.0), 0.9, 0, 0.0, 0.0], ["hart", c + Vector2(6.6, -13.0), 1.6, 1, 0.0, 0.0], ["ass", c + Vector2(-0.8, -11.5), 1.7, 2, 1.0, 0.0], ["lamb", c + Vector2(-1.7, -6.9), 2.2, 1, 0.0, 0.0], ["lamb", c + Vector2(0.1, -7.6), 2.6, 2, 0.7, 0.0], ["lamb", c + Vector2(-2.6, -8.0), 3.4, 0, 0.0, 0.0], ["fox", c + Vector2(3.6, -6.8), 1.5, 2, 1.0, 0.0], ["hare", c + Vector2(1.7, -6.0), 2.4, 0, 0.0, 0.0], ["dove", c + Vector2(0.55, -5.6), 2.2, 0, 0.0, 0.0], ["dove", c + Vector2(-0.4, -7.5), 1.2, 5, 1.0, 1.7], ["raven", c + Vector2(-3.2, -6.0), 4.2, 0, 0.0, 0.0]]
	if want.call(""): look.call(c, 1.62, c + Vector2(0, -9), 0.55, 58.0); await play.call(herd, 1.6); await snap.call("")
	if want.call("near"): look.call(c + Vector2(0.2, -1.8), 0.95, c + Vector2(0, -8), 0.45, 52.0); await play.call(herd, 1.6); await snap.call("near")
	if want.call("far"): look.call(c, 1.62, c + Vector2(0, -20), 0.5, 36.0); await play.call(row.call(PI * 0.5, 0, 0.0, 1.7, -20.0, c).map(func(q): return [q[0], lawn.call(q[1], 0.3) if q[0] in ["fox", "hare", "dove", "raven"] else q[1]] + q.slice(2)), 1.2); await snap.call("far")
	if want.call("lawn"): var o: Vector2 = lawn.call(c, 13.0); look.call(o + Vector2(5, 11), 1.62, o + Vector2(0, -9), 0.5, 40.0); await play.call(row.call(PI * 0.5, 0, 0.0, 1.7, -10.0, o), 1.2); await snap.call("lawn")
	if want.call("front"): look.call(c, 1.2, c + Vector2(0, -9), 0.6, 50.0); await play.call(row.call(PI, 0, 0.0, 1.25, -9.0, c), 1.2); await snap.call("front")
	if want.call("walk"): look.call(c, 1.0, c + Vector2(0, -9), 0.6, 58.0); await play.call(row.call(PI * 0.5, 2, 1.0, 1.7, -9.0, c + Vector2(1.6, 0)), 1.65); await snap.call("walk")
	if want.call("run"): look.call(c, 1.0, c + Vector2(0, -9), 0.6, 58.0); await play.call(row.call(PI * 0.5, 3, 9.0, 1.7, -9.0, c + Vector2(12.0, 0)), 1.3); await snap.call("run")
	if want.call("slope"):
		var best := c; var most := 0.0
		for x in range(-60, 61, 6): for z in range(-60, 61, 6): var q := c + Vector2(x, z); var h := absf(w.terrain.height(q.x + 4.0, q.y) - w.terrain.height(q.x - 4.0, q.y)) / 8.0; if h > most and h < 0.5: most = h; best = q
		look.call(best + Vector2(0, 9), 1.4, best, 0.5, 56.0); await play.call(row.call(PI * 0.5, 2, 1.0, 1.6, 0.0, best + Vector2(1.6, 0)), 1.65); await snap.call("slope"); print("SHOT slope %.2f" % most)
	if want.call("steps"):   # the same foot stays on the same blade of grass: six pictures from one place
		look.call(c, 0.7, c + Vector2(0, -4), 0.45, 44.0); for i in 6: await play.call([["hart", c + Vector2(1.7, -5.0), PI * 0.5, 2, 1.3, 0.0], ["lion", c + Vector2(-0.4, -4.4), PI * 0.5, 2, 1.0, 0.0], ["lamb", c + Vector2(1.6, -3.4), PI * 0.5, 2, 0.7, 0.0]], 1.0 + i * 0.133); await snap.call("step%d" % i)
	get_tree().quit()
func _go(p: Player, v: float) -> void: p.pos += p.fwd() * v * get_process_delta_time(); p.pos.y = w.terrain.height(p.pos.x, p.pos.z); p.ground_speed = v; p.vel = p.fwd() * v
## Shots that a function of their own plays from beginning to end.
const PLAYED := [
	"aloft",
	"along",
	"banner",
	"beast",
	"beasts",
	"beasts_night",
	"bells",
	"belly",
	"blink",
	"bow",
	"bulge",
	"cab",
	"camp",
	"carve",
	"caverns",
	"chains",
	"chariots",
	"chronicle",
	"clouds",
	"cords",
	"damage",
	"depths",
	"desert",
	"dove",
	"dream",
	"drive",
	"drum",
	"duel",
	"dye",
	"eagle",
	"eyes",
	"flows",
	"friends",
	"glide",
	"grove",
	"horns",
	"ice",
	"leaf",
	"lens",
	"levels",
	"linen",
	"naming",
	"parley",
	"people",
	"plagues",
	"prayer",
	"ride",
	"river",
	"seasons",
	"seize",
	"servants",
	"smite",
	"sold",
	"spoils",
	"stream",
	"swift",
	"tiers",
	"tower",
	"ui",
	"visions",
	"wonders",
	"works",
]
func tick(dt: float) -> void:
	if a.shot in ["clear", "dive", "reach"]: t += dt; return
	if a.shot in PLAYED + FORTS.keys() + FRUIT.keys() + MERCHANTS.keys() + FEAST + FLOOD.keys() + TEMPLE.keys() + VILLAGE.keys() + CROWD + ALONG.keys().map(func(k): return "along_" + k) or String(a.shot).begins_with("keep_") or String(a.shot).begins_with("serpent"): t += dt; return
	if a.shot in ["step", "mirror"]: frames += 1; if frames >= int(a.get("frames", 40)): set_script_done()
	if a.shot in ["step", "mirror"]: return
	if a.shot in ["farm", "fishing"]: t += dt; return
	if a.shot in SCROLL_SHOTS: t += dt; return
	if a.shot == "readout": t += dt; return
	t += dt; frames += 1
	if a.shot in ["sand"]: w.player.pos = w.terrain.at(Vector2(20 - t * 9.0, 262 + t * 3.0)); w.player.ground_speed = 6.0; w.player.body_yaw = 1.2
	if a.shot == "prints" and frames == 4: for i in 60: w.tv.stamp(w.terrain.at(Vector2(30 - i * 0.5, 244 + i * 0.52)), 0.8, 0.13, 0.23, 0.115, 0.05); w.tv.stamp(w.terrain.at(Vector2(4 + i * 0.5, 247 + i * 0.3)), -1.1, 0.5, 0.36, 0.16, 0.07)
	if a.shot == "thopter": _flight(dt)
	place(); if a.shot == "bench": bench(); return
	if a.shot == "frames": flight(); return
	if frames >= int(a.get("frames", CRANE[a.shot][1] if a.shot in CRANE else 26)): set_script_done()
## `--shot thopter --as park` or dive, `--eye x,y,z` from the machine.
func _flight(dt: float) -> void:
	var how: String = a.get("as", "fly")
	for e in Net.sim.ents.values():
		if e.kind != "thopter": continue
		if how == "park": e.driver = 0; continue
		e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 24.0 * dt; e.y = w.terrain.height(e.pos.x, e.pos.y) + (9.0 if how == "fly" else 70.0 - t * 24.0)
	for x in w.ents.view.values(): if x.kind == "thopter" and frames < 4 and how != "park": x.power = 1.0; x.gear = 1.0
var done := false
func set_script_done() -> void:
	if done: return
	done = true; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a.out); print("SHOT ", a.out, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " cpu ms ", snappedf(w.frame_ms, 0.01), " sim ms ", snappedf(Net.sim_ms, 0.01)); if a.has("census"): await _census()
	get_tree().quit()
## `--census`: where the triangles and draw calls of this picture come from, in thousands and pieces. Found by hiding one group after the other.
func _census() -> void:
	var v := get_viewport().get_viewport_rid(); var ask := func(kind: int, what: int) -> int: return RenderingServer.viewport_get_render_info(v, kind, what)
	var count := func() -> Array:
		for i in 3: await RenderingServer.frame_post_draw
		var counts := []; for q in 2: for x in [RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]: counts.append(ask.call(q, x))
		return counts
	var a0: Array = await count.call(); print("SHOT seen: %d draws, %d thousand triangles\nSHOT shadows: %d draws, %d thousand triangles" % [a0[0], a0[1] / 1000, a0[2], a0[3] / 1000])
	var r := w.garden.census(w.cam_pos()); for k in r: print("SHOT plants %s: %d, %d thousand all around" % [k, r[k][0], r[k][1]])
	var groups := {}; var fields := {}
	for n: Node3D in w.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree(): continue
		var top: Node = n; while top.get_parent() != w: top = top.get_parent()
		if top is Feature: groups["feature " + top.id] = [top]; fields["feature " + top.id] = 1; continue   # it shows and hides its parts by itself
		var g := n as MultiMeshInstance3D; var m: Mesh = g.multimesh.mesh if g and g.multimesh else (n.mesh if n is MeshInstance3D else null); var from: String = top.get_script().get_global_name() if top.get_script() else top.get_class()
		var k: String = from + " " + (m.resource_path.get_file().get_slice(".", 0) if m and m.resource_path else n.get_class()); groups[k] = groups.get(k, []) + [n]; fields[k] = m.get_surface_count() if m else 1
	for k in groups:
		if k.begins_with("Player") or k.begins_with("SkyView"): continue
		for n in groups[k]: n.visible = false
		var b: Array = await count.call(); for n in groups[k]: n.visible = true
		var d: int = a0[0] - b[0] + a0[2] - b[2]; if d > 7 or a0[1] - b[1] + a0[3] - b[3] > 20000: print("SHOT %4d draws, %5d thousand triangles seen, %4d draws, %5d thousand triangles in shadows: %s, %d of them with %d materials" % [a0[0] - b[0], (a0[1] - b[1]) / 1000, a0[2] - b[2], (a0[3] - b[3]) / 1000, k, groups[k].size(), fields[k]])
	get_tree().quit()
## Hitch hunt: crosses the planet at the speed of an ornithopter while things are built, wrecked, fought over and saved.
var _herd := 0
func flight() -> void:
	Probe.next(t); var clock := Time.get_ticks_usec(); if frames == 60: Probe.parts.clear(); Probe.worst.clear()   # the first second is loading
	if a.has("pages"):   # with a screen: from one frame to the next, a great moment every ten seconds. The garden is not drawn, or software Vulkan would hide everything else
		get_viewport().disable_3d = true; if frames > 60: Probe.parts.get_or_add("whole", PackedInt32Array()).append(clock - _last)
		if a.pages == "x" and frames % 600 == 200: w.on_message("page", ["worm_slain", "And the serpent was slain, and they measured it twice; and the second time it was longer.", frames])
	_last = clock
	var far := 150.0 if a.has("herd") else 800.0; var x := -far + fmod(t * 45.0, 2.0 * far); var e := Vector3(x, 0, sin(t * 0.4) * 260.0); e.y = w.terrain.height(e.x, e.z) + 12.0; w.player.pos = e; cam.look_at_from_position(e, e + Vector3(20, -3, cos(t * 0.4) * 8.0)); var s := Net.sim; var k := frames % 120
	if a.has("lay"): _hanging()
	if frames == 30: s.parts.multitude.love = {s.players[w.my_id].name: 100.0}   # fifty of them come along
	if a.has("deck"): for i in Stage.FOLK.size(): var q: Sim.P = s.players[2 + i]; q.stamp = s.time; q.deck = Stage.FOLK[i][0] + Vector3(sin(t * 2.0), 0, cos(t * 2.0)) * 0.5   # they walk about on it
	if a.has("plague") and frames == 240: s.level = maxi(s.level, Data.PLAGUE.level); s.parts.plagues.begin(a.plague); Probe.lap("plague begins")   # --plague frogs
	if a.has("herd"): _herd = maxi(_herd, w.feature("beasts").near.size() / 6)
	@warning_ignore("integer_division")
	if k == 20: s.request(1, "line", ["belt2", range(20).map(func(i): return [Vector2i(-60 + i, 60 + (frames / 120) % 30), 0])])
	if k == 20: Probe.lap("build line")
	@warning_ignore("integer_division")
	if k == 40: s.request(1, "build", ["turret", Vector2i(-60 + (frames / 120) * 3 % 60, 95), 0])
	if k == 40: Probe.lap("build one")
	if k == 60: w.effect("explode", w.terrain.at(Vector2(x + 30, e.z)), 0)
	if k == 80: for q in s.fac.all.values(): if q.type == "belt2" and q.pos.y >= 60 and q.pos.y < 90: s.request(1, "remove", [q.id]); break
	@warning_ignore("integer_division")
	if k == 100: var L := ["build", "research", "market", "map", "stores", "deeds"]; Probe.go(); w.hud.tab = L[frames / 120 % 6]; w.hud.rebuild(true); Probe.lap("window " + w.hud.tab)
	if k == 110: w.hud.close(); w.player.control = false
	if frames % 700 == 0: Probe.go(); s.to_save(false).duplicate(true); s.fac.capture(); Probe.lap("save")
	if t > float(a.get("seconds", "40")) and not done:
		done = true; if a.has("herd"): print("HERD ", _herd, " shown at once")
		print("PAGES ", w.feature("chronicles").pages.size()); Probe.report(); get_tree().quit()

## `--shot frames --lay`: from the third second a tablet of 1024 pieces hangs at the crosshair for five seconds and moves on by a tile every
## five frames. Then it is laid where all of it can stand, and taken back three seconds later. --hole: a stream lies in its hall by then,
## so no room is closed and no shelf can stand.
const LAYS := 3.0; var _full := 0; var _room := Vector2.INF
func _hanging() -> void:
	var f := w.feature("tablets"); var p := w.player; var part = Net.sim.parts.tablets; var since := t - LAYS
	if _full == 0 and since > -2.5:
		@warning_ignore("integer_division")
		var rows := Stage.hall(17); for i in 9: rows.append(["smelter", 19 + i % 3 * 4, i / 3 * 4, i % 4, "plate", ""])
		@warning_ignore("integer_division")
		for i in 80: rows.append(["belt1", i % 20, 20 + i / 20, 0, "", ""])
		var full := {name = "Full", size = Vector2i(32, 32), rows = rows}; _full = 1; part._add(full, "Ilyra"); f.bodies[part.list[-1].id] = full; var states := PackedByteArray(); var laid := Pattern.order(rows)
		for i in 400:   # before the clock runs, see `flight`
			var at := Vector2i(Vector2.from_angle(i * 2.4) * sqrt(i) * 14.0) + Vector2i(0, -100); Pattern.check(Net.sim.fac, Data.TECHS, laid, at, states, 0, rows.size()); if states.count(Pattern.FREE) == rows.size(): _room = Vector2(at + Vector2i(16, 16)) * 2.0; break
		print("a tablet of %d pieces, room for it at %s" % [rows.size(), _room])
	if since < 0.0 or since > 11.0 or not _room.is_finite(): return
	if _full == 1 and a.has("hole"): var h := Net.sim.fac.add("belt1", Vector2i(_room / 2.0) - Vector2i(8, 8), 0); w.placed([h.id, h.type, h.pos, h.rot, h.hp, "", ""], false)
	if _full == 1: _full = 2; Probe.go(); f.hang(part.list[-1].id); Probe.lap("hang")
	var e := w.terrain.at(_room + Vector2(int(minf(since, 5.0) * 12.0) * 2 - 120, 20)); p.pos = e; p.vel = Vector3.ZERO; p.cam.look_at_from_position(e + Vector3(0, 20, 0), w.terrain.at(_room + Vector2(e.x - _room.x, 0)))
	if a.has("mirror") and _full == 2 and f.turns & 4 != (4 if since > 2.0 and since < 4.0 else 0): Probe.go(); f.command("mirror"); Probe.lap("mirror")   # there and back
	if since > 5.5 and _full == 2: _full = 3; Probe.go(); f.press(); Probe.lap("lay")
	if since > 8.5 and _full == 3: _full = 4; var n: int = part.last.get(w.my_stat()[1], {ids = []}).ids.size(); var all: int = part.list[-1].n - (291 if a.has("hole") else 0); print("LAID %s: %d of %d" % ["all" if n == all else "NOT all", n, all]); f.unhang(); f._take_back()
	if since > 10.8 and _full == 4: _full = 5; var n: int = Net.sim.fac.shell.values().filter(func(q): return q.type == "roof").size(); print("LAID and all taken back" if n == 0 else "LAID NOT taken back: %d" % n)

## Benchmark: flies a fixed circle over a full base with harvesters and a battle, then prints frame statistics. `--report FILE`, for the console: a round before it that does
## not count, so that all shaders are there, and the result with what it was measured on goes into that file.
var _us: PackedInt64Array = []; var _cpu := 0.0; var _gpu := 0.0; var _last := 0
func bench() -> void:
	var n := int(a.get("frames", 600)); var warm := n if a.has("report") else 60; var an := TAU * fposmod(float(maxi(frames - warm, 0) if warm == 60 else mini(frames, warm + n)) / n, 1.0); var vp := get_viewport().get_viewport_rid(); var now := Time.get_ticks_usec()
	cam.fov = 60.0; var e := Vector3(sin(an) * 95.0, 0, cos(an) * 95.0); e.y = w.terrain.height(e.x, e.z) + 16.0; cam.look_at_from_position(e, Vector3(0, w.terrain.height(0, 0) + 5.0, 0))
	var ask: bool = not a.has("plain")   # the answer makes the game wait for the render thread
	if frames == 1 and a.has("report"): Settings.auto = false; Settings.v.dynres = false; Settings.v.gen = 0; Settings.apply()   # every picture drawn, and all of one size
	if frames == 1: RenderingServer.viewport_set_measure_render_time(vp, ask); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	if frames > warm: _us.append(now - _last)
	if frames > warm and ask: _cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp); _gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	_last = now
	if done or frames < warm + n: return
	done = true; var sum := 0; for x in _us: sum += x
	_us.sort(); var worst := _us[int(_us.size() * 0.99)]
	var said: String = "%s | avg %.1f fps | 1%% low %.1f fps | render cpu %.2f ms | gpu %.2f ms | sim %.2f ms | %d draws | %d triangles" % [RenderingServer.get_video_adapter_name(), 1e6 * _us.size() / sum, 1e6 / worst, _cpu / n, _gpu / n, Net.sim_ms, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]; print("BENCH ", said)
	if a.has("report"):
		var size := get_window().size; var f := FileAccess.open(a.report, FileAccess.WRITE); if f: f.store_string("Industrial Messiah %s | %s | %s | %s, %dx%d at %d %%, rays %d | %s" % [Data.VERSION, OS.get_name(), OS.get_processor_name(), Settings.PRESETS[Settings.preset] if Settings.preset >= 0 else "Custom", size.x, size.y, roundi(Settings.v.scale * 100.0), int(Settings.v.rt), said]); f.close()
	get_tree().quit()

## The flattest sand near a spice field, for things of fifty metres.
static func _flat(s: Sim) -> Vector2:
	var c := Data.erg_center(0); var best := c; var low := INF
	for i in 400:
		var q := c + Vector2.from_angle(i * 2.4) * i * 0.4; var lowest := INF; var b := -INF
		for k in 16: var h := s.terrain.height(q.x + cos(k * TAU / 16.0) * (14.0 + 12.0 * (k % 2)), q.y + sin(k * TAU / 16.0) * (14.0 + 12.0 * (k % 2))); lowest = minf(lowest, h); b = maxf(b, h)
		if b - lowest < low and s.spice.amount_at(q) > 0.0: low = b - lowest; best = q
	return best

## `--shot rest`: the light of the seventh day over base and meadow, morning, noon and evening. `race`, `derby`, `hide` and `contest` play the game with
## three friends, seen by whoever plays. `wreath`: on every cut of hair and everything worn on it, the last with horns. --only takes some of the pictures. Each ends by itself.
const FEAST := ["rest", "race", "derby", "hide", "contest", "wreath"]
func _feast() -> void:
	var p := w.player; var s := Net.sim; cam = p.cam; var out := String(a.out).trim_suffix(".png"); var g: Games = s.parts.games; var f := w.feature("games"); var crew_ := []; s.raid_t = 1e9; s.storm_t = 1e9
	var step := func(sec: float, each := Callable()) -> void:
		var e := t + sec; while t < e - 0.001:
			RenderingServer.render_loop_enabled = t > e - 0.4 and sec > 0.1; for q: Sim.P in crew_: q.stamp = s.time
			if each: each.call(get_process_delta_time())
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = sec > 0.1
	var snap := func(n: String) -> void:
		if a.has("only") and not n in String(a.only).split(","): return
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_%s.png" % n); print("SHOT %s " % a.shot, n)
	w.hud.visible = true; s.parts.sabbath.begin(); w.sky.gold = 1.0
	if a.shot == "wreath":
		s.parts.sabbath.phase = ""; w.sky.gold = 0.0; w.hud.visible = false; p.control = false; p.camera_owned = false; p.pos = w.terrain.at(Vector2(24, 60)); var at := Vector2(24, 26); cam.fov = 22.0; var row := []; for i in Look.HAIRS.size(): row.append([Look.HAIR, i])
		for i in range(1, Look.CROWNS.size()): row.append([Look.CROWN, i])
		row.append([Look.CROWN, 0]); for i in 5: var q := s.join(2 + i, ["Benjamin", "Ilyra", "Tahn", "Ruth", "Noah"][i]); q.pos = w.terrain.at(at + Vector2(i * 0.62 - 1.24, 0)); q.yaw = PI; q.look = PI; g.wreaths[q.name] = s.day() + 7
		for k in ceili(row.size() / 5.0):
			for i in 5: var o: Array = row[mini(k * 5 + i, row.size() - 1)]; var l := Look.any(30 + k * 5 + i); l[Look.CROWN] = 0; l[o[0]] = o[1]; w.looks[2 + i] = l; w.ents.dress(2 + i)
			s.parts.scapegoat.goat = "Noah" if (k + 1) * 5 >= row.size() else ""; s.parts.scapegoat.time_left = 3600.0
			for d in [1.0, -1.0]: var eye := w.terrain.at(at + Vector2(0.5, 5.2 * d)); eye.y = w.terrain.at(at).y + 2.2; cam.look_at_from_position(eye, w.terrain.at(at) + Vector3.UP * 1.5); await step.call(0.8); await snap.call("%d%s" % [k, "" if d > 0.0 else "b"])
		get_tree().quit(); return
	if a.shot == "rest":
		w.hud.visible = o_hud(); p.control = false; p.camera_owned = false
		for q in [["plain", 0.36, "hub"], ["hub", 0.36, "hub"], ["noon", 0.47, "sand"], ["evening", 0.735, "dusk"], ["night", 0.93, "night"]]:
			s.clock = q[1]; w.st.clock = q[1]; w.sky.clock = q[1]; s.parts.sabbath.phase = "" if q[0] == "plain" else "rest"; w.feature("sabbath").rest = float(q[0] != "plain"); w.sky.gold = w.feature("sabbath").rest
			var c: Array = SHOTS[q[2]]; var from: Vector3 = c[1]; from.y += w.terrain.height(from.x, from.z) + (1.7 if from.y == 0.0 else 0.0); var to: Vector3 = c[2]; if from.y > 0.0 and q[2] != "hub": to.y += w.terrain.height(to.x, to.z)
			p.pos = w.terrain.at(Vector2(to.x, to.z)); cam.fov = c[3]; cam.look_at_from_position(from, to); var on := float(q[0] != "plain"); await step.call(1.2, func(_d): w.sky.gold = on); await snap.call(q[0])
		get_tree().quit(); return
	for i in 3: var q := s.join(2 + i, ["Benjamin", "Ilyra", "Tahn"][i]); q.guise = Look.any([8, 3, 5][i]); w.looks[2 + i] = q.guise; q.pos = w.terrain.at(Vector2(6.0 + i * 2.0, 14.0)); crew_.append(q)
	p.control = true; p.camera_owned = true; Settings.v.cab = a.has("cab"); g.request(s.players[1], "game_call", [a.shot]); if a.shot != "derby": for q in crew_: g.request(q, "game_join", [])
	await step.call(0.3); g.time_left = 0.0; await step.call(0.4)
	match a.shot:
		"contest":   # you carry their banner home, seen from outside and then through your own eyes
			var k: int = g.who[1].score; var home: Vector2 = g.bases[k]; var theirs: Vector2 = g.bases[1 - k]; var way := (theirs - home).normalized(); var side := way.orthogonal(); g.time_left = 0.0; await step.call(0.4)
			var n := 0; for q: Sim.P in crew_: n += 1; var stood: Vector2 = home.lerp(theirs, [0.35, 0.6, 0.75][n - 1] as float) + side * ([-5.0, 4.0, -2.0][n - 1] as float); q.pos = w.terrain.at(stood); var to: Vector2 = home - stood; q.yaw = atan2(-to.x, -to.y) + (PI if g.who[q.peer].score == k else 0.0); q.look = q.yaw
			p.pos = w.terrain.at(theirs); await step.call(0.8); var at := theirs.lerp(home, 0.3); p.pos = w.terrain.at(at); p.yaw = atan2(way.x, way.y); p.pitch = -0.05
			g.points = [1, 1]; g.points[k] = 1; g._tell(); await step.call(0.8)
			p.camera_owned = false; var eye := w.terrain.at(at + way * 7.0 + side * 4.0) + Vector3.UP * 3.4; cam.fov = 60.0; cam.look_at_from_position(eye, w.terrain.at(home.lerp(at, 0.4)) + Vector3.UP * 1.2); p.view.first_person = false; p.view.own_blend = 0.0; await step.call(0.6); await snap.call("carry")
			p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; await step.call(0.8); await snap.call("eyes")
			p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; eye = w.terrain.at(home + way * 8.0 + side * 5.0) + Vector3.UP * 4.0; cam.look_at_from_position(eye, w.terrain.at(home) + Vector3.UP * 1.2); await step.call(0.6); await snap.call("base")
		"race":
			var l := Games.gates(w.terrain); var way := func(dt: float) -> void:
				for q: Sim.P in crew_: var e: Sim.Ent = s.ents.get(q.worm); if e: var goal: Vector2 = l[g.who[q.peer].score] - e.pos; e.yaw = rotate_toward(e.yaw, atan2(-goal.x, -goal.y), dt * 0.9); q.steer = Vector3(e.pos.x - sin(e.yaw) * 19.0 * dt, 0, e.pos.y - cos(e.yaw) * 19.0 * dt); q.steer_yaw = e.yaw; if goal.length() < 12.0 and g.phase == "run": g._gate(q, g.who[q.peer].score, g.G.race.most - g.time_left)
				var n: int = f._times.size(); if g.phase == "run" and n < l.size(): var d: Vector2 = l[n] - p.vpos; p.yaw = rotate_toward(p.yaw, atan2(-d.x, -d.y), dt * 0.8)
			await step.call(1.4, way); await snap.call("start"); await step.call(4.0, way); await snap.call("way")
			for i in 400: if p.vpos.distance_to(l[f._times.size()]) > 34.0: await step.call(0.05, way)
			await step.call(0.3, way); await snap.call("gate"); await step.call(1.6, way); await snap.call("through"); await step.call(0.6, way); await snap.call("next")
		"derby":
			var ram := func(dt: float) -> void:
				var foe: Dictionary = {}; for e in w.ents.view.values(): if e.sub == "lent" and e.id != p.vehicle and (foe.is_empty() or e.pos.distance_to(p.vpos) < foe.pos.distance_to(p.vpos)): foe = e
				if foe: var d: Vector2 = foe.pos - p.vpos; var off := angle_difference(p.vyaw, atan2(-d.x, -d.y)); _key(KEY_W, true); _key(KEY_A, off > 0.1); _key(KEY_D, off < -0.1); p.yaw = lerp_angle(p.yaw, p.vyaw, dt * 3.0)
			await step.call(1.0); await snap.call("start"); await step.call(3.0, ram); await snap.call("ring")
			for i in 600: if f._hit.is_empty(): await step.call(0.02, ram)
			await step.call(0.15, ram); await snap.call("bump"); p.yaw += 1.2; g.time_left = 100.0; g._tell(); await step.call(1.4); await snap.call("late"); for k in [KEY_W, KEY_A, KEY_D]: _key(k, false)
		"hide":
			g.seeker = [2]; g._tell(); p.pos = w.terrain.at(g.spot + Vector2(0, 26)); p.yaw = 0.0; p.pitch = -0.04; p.view.first_person = true; p.view.own_blend = 1.0; w.garden.update(p.pos, 0.0, true); await step.call(0.6); await snap.call("hider")
			p.pos = w.terrain.at(g.spot + Vector2(0, 44)); p.yaw = PI; await step.call(0.6); await snap.call("ring"); g.seeker = [1]; g._tell(); await step.call(0.5); await snap.call("count"); g.time_left = 0.0
			for i in 3: crew_[i].pos = w.terrain.at(g.spot + [Vector2(-9, 30), Vector2(14, 24), Vector2(3, 41)][i]); crew_[i].anim = Figures.KNEEL
			await step.call(0.6); p.pos = w.terrain.at(g.spot + Vector2(0, 38)); p.yaw = 0.0; await step.call(0.6); await snap.call("seek")
			var to: Vector3 = crew_[0].pos; p.pos = w.terrain.at(Vector2(to.x + 0.6, to.z + 3.4)); var d := to + Vector3.UP - (p.pos + Vector3.UP * 1.7); p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length()); f._got.clear(); f._look = 0.0
			await step.call(0.45); await snap.call("eye"); await step.call(1.0); await snap.call("found")
			g._over([1, 3]); await step.call(1.6); await snap.call("end"); w.hud.visible = false; p.camera_owned = false; p.view.first_person = false; p.view.own_blend = 0.0; cam.fov = 34.0; cam.look_at_from_position(p.pos + p.fwd() * 2.4 + Vector3.UP * 1.9, p.pos + Vector3.UP * 1.62); await step.call(0.6); await snap.call("wreath")
	get_tree().quit()
## `--shot ui`: the interface in every situation and every window, one picture each, over one still view. `--only main,map` takes just those,
## `--bg FILE` puts a picture behind it instead of the desert, which saves a minute. Add --pad x, --set-ui 1.4 or another resolution.
## `--only build --tip beacon` shows what the card of one building says. `--reach x` walks every window with a controller instead, see `_dpad`.
const UI_WINDOWS := {
	build = 0,
	build_farm = 3,
	build_far = 9,
	build_found = 0,
	recipes = 0,
	recipes_long = 0,
	recipes_spoil = 0,
	wiki = 0,
	wiki_table = 0,
	wiki_found = 0,
	research = 0,
	market = 0,
	market_none = 0,
	famine = 0,
	fleet = 1,
	contracts = 2,
	charters = 3,
	buy = 4,
	map = 0,
	map_feud = 0,
	parley = 0,
	parley_ask = 0,
	parley_demand = 0,
	parley_envoy = 0,
	parley_envoy_busy = 0,
	parley_greet = 0,
	parley_offer = 0,
	parley_side = 0,
	parley_tribute = 0,
	parley_war = 0,
	stores = 0,
	ledger = 0,
	marks = 0,
	idle = 0,
	idle_none = 0,
	workshop = 0,
	workshop_hidden = 0,
	workshop_gear = 0,
	deeds = 0,
	tablets = 0,
	tablets_name = 0,
	tablets_none = 0,
	tablets_shelf = 0,
	tablets_shelf_none = 0,
	law = 0,
	law_none = 0,
	law_full = 0,
	law_change = 0,
	games = 0,
	games_call = 0,
	chariots = 0,
	chariots_stop = 0,
	chariots_new = 0,
	chariots_none = 0,
	chariots_full = 0,
	chariots_idle = 0,
	chariots_copy = 0,
	chariots_shared = 0,
	harbour = 0,
	harbour_load = 0,
	harbour_haggle = 0,
	harbour_new = 0,
	harbour_none = 0,
	writings = 0,
	scrolls = 0,
	scrolls_open = 0,
	map_scrolls = 0,
	damage = 0,
	map_damage = 0,
	away = 0,
	refiner = 0,
	crafter = 0,
	port = 0,
	eye = 0,
	parting = 0,
	meeting = 0,
	power = 0,
	living = 0,
	withered = 0,
	map_land = 0,
	map_idle = 0,
	map_fertile = 0,
	orders = 0,
	orders_none = 0,
	pins = 0,
	pins_none = 0,
	pin_plate = 0,
	tasks = 0,
	tasks_none = 0,
	task_sheet = 0,
	task_plate = 0,
	task_pick = 0,
	pause = 0,
	journal = 0,
	problem = 0,
	rules = 0,
	tidings = 0,
	chronicles = 0,
	beasts = 0,
	callings = 0,
	flood = 0,
	flood_raft = 0,
	temple = 0,
	temple_done = 0,
	invite = 0,
	invite_in = 0,
	invite_online = 0,
	crew = 0,
	crew_online = 0,
	like0 = 0,
	like1 = 1,
	like2 = 2,
	like3 = 3,
	like4 = 4,
	like5 = 5,
	set0 = 0,
	set1 = 1,
	set2 = 2,
	set3 = 3,
	set4 = 4,
	set5 = 5,
	set6 = 6,
	set_pad = 6,
	set_asks = 6,
}
## Pictures of a window that has another name than the picture.
const UI_OF := {
	build_far = "build",
	build_farm = "build",
	build_found = "build",
	buy = "market",
	chariots_copy = "chariots",
	chariots_full = "chariots",
	chariots_idle = "chariots",
	chariots_new = "chariots",
	chariots_none = "chariots",
	chariots_shared = "chariots",
	chariots_stop = "chariots",
	charters = "market",
	contracts = "market",
	crew_online = "crew",
	famine = "market",
	fleet = "market",
	games_call = "games",
	harbour_haggle = "harbour",
	harbour_load = "harbour",
	harbour_new = "harbour",
	harbour_none = "harbour",
	invite_in = "invite",
	invite_online = "invite",
	law_change = "law",
	law_full = "law",
	law_none = "law",
	like0 = "likeness",
	like1 = "likeness",
	like2 = "likeness",
	like3 = "likeness",
	like4 = "likeness",
	like5 = "likeness",
	parley_ask = "parley",
	parley_demand = "parley",
	parley_envoy = "parley",
	parley_envoy_busy = "parley",
	parley_greet = "parley",
	parley_offer = "parley",
	parley_side = "parley",
	parley_tribute = "parley",
	parley_war = "parley",
	map_scrolls = "map",
	market_none = "market",
	recipes_long = "recipes",
	recipes_spoil = "recipes",
	scrolls_open = "scrolls",
	set0 = "settings",
	set1 = "settings",
	set2 = "settings",
	set3 = "settings",
	set4 = "settings",
	set5 = "settings",
	set6 = "settings",
	set_asks = "settings",
	set_pad = "settings",
	tablets_name = "tablets",
	tablets_none = "tablets",
	tablets_shelf = "tablets",
	tablets_shelf_none = "tablets",
	workshop_gear = "workshop",
	workshop_hidden = "workshop",
}
const UI_VIEWS := ["spawn", "early", "main", "full", "place_calm", "more", "armed", "sword", "jaw", "place", "place_no", "hang", "drive", "lift", "prompt", "reins", "carried", "wade", "toasts", "deed", "frogs", "locusts", "darkness", "blood", "tip", "warn", "omen", "captions", "gestures", "signs", "raid", "worm", "rank", "dead", "chat", "demand", "demand_side", "demand_tribute", "vote", "voted", "votes", "covenant", "rain_ask", "ask", "work_on", "game", "count", "seek", "blessed", "reading", "dream", "fruit", "curses", "naming", "taming", "voices", "silent", "slow_line", "dead_silent", "finale", "report", "console", "console_small", "fed", "tend"]
## The table of the houses as it is at a given moment: how `house` stands (`mood`: hostile, neutral, friend), `offer`: it has made one. `full`: with all there can be on it at once,
## for the room it takes. What the host's part keeps is set, so that its next word says the same.
func _parley_state(s: Sim, house: int, mood: String, offer: bool, full: bool, war := false) -> void:
	var f := w.feature("parley"); var part = s.parts.parley; s.level = 9; w.st.level = 9; s.credits = 250000.0; w.st.credits = s.credits
	var x: float = {hostile = -55.0, neutral = 8.0, friend = 58.0}[mood]; var rep := [12.0, -20.0, 4.0, -8.0]; rep[house] = x; if full: rep[Wrath.rival(house)] = 64.0
	s.rep = rep.duplicate(); w.st.rep = rep.duplicate(); for k: String in Data.ITEMS: s.storage[k] = 400; w.st.storage[k] = 400
	f.house = house; part.pacts = []; part.offers = {}; part.oath = 0.0; s.parts.war.take({}); w.feature("war").state({}); part.purse = [1.0, 1.0, 1.0, 1.0]; f.drafts.clear()
	var wants: Array = Data.HOUSES[house].wants
	if full:
		var other := (house + 1) % 4; for id: String in f.PACTS: part.pacts.append([house, id, Data.PARLEY.pacts[id].last * 0.2, other if id == "hold" else -1])
		part.oath = 7100.0; w.st.storage[wants[0]] = 99999999
		if not offer: f.drafts[house] = {give = 999999999.0, item = wants[0], n = 99999999, take = 999999999.0, pacts = f.PACTS.duplicate(), foe = other, debt = true}
	elif mood == "neutral": part.pacts = [[house, "passage", 2750.0, -1]]
	elif mood == "friend" and not offer: part.pacts = [[house, "trade", 4100.0, -1]]
	if offer:
		part.offers[house] = {terms = {give = 12400.0, item = wants[1] if full else "", n = 180 if full else 0, take = 0.0, pacts = ["aid", "passage"] if full else ["aid"], foe = -1}, left = 571.0}
		part.offers[(house + 2) % 4] = {terms = {give = 900.0, item = "", n = 0, take = 0.0, pacts = ["trade"], foe = -1}, left = 300.0}
	_envoys(s, house, Data.ENVOYS.owed if full else 0)
	if war:   # the most a war can come to: at war with this one and two others, and war declared on the last
		var l := range(4).filter(func(h): return h != house); part.pacts = []; part.offers = {}; f.drafts.clear()
		s.parts.war.take({at = [house, l[0], l[1]], soon = {l[2]: 95.0}, league = [house, 6900.0, [l[0], l[1]]]}); w.feature("war").state(s.parts.war.state())
	var man: Leaders = s.parts.leaders; man.learned = [[], [], [], []]; man.learned[house] = man.traits(house).slice(0, 2 if full else 1); w.feature("leaders").state(man.state())
	var x_ := int(x); var why: Dictionary = {works = -24, charter = -16, dig = -15} if mood == "hostile" else {gift = 22, filled = 30, bargain = 6} if mood == "friend" else {gift = 14, filled = 10, charter = -7, dig = -9}
	if full: why = {before = 99, load = -99, filled = 98, rival = -98, gift = 97, wreck = -97, bargain = maxi(x_, 0) + 10, stronghold = x_ - maxi(x_, 0) - 10}
	s.parts.opinions.why = [{}, {}, {}, {}]; for k: String in why: s.parts.opinions.why[house][k] = [float(why[k]), Data.OPINIONS.last.get(k, Data.OPINIONS.last.default) * 0.8]
	w.feature("opinions").state(s.parts.opinions.state())
	f.state(part.state()); if full: f.told.fear = [15.0, 15.0, 15.0, 15.0]
	if war: f.drafts[house] = {give = 48000.0, item = "", n = 0, take = 0.0, pacts = ["peace"], foe = -1}
	if not offer and not full and not war: f.drafts[house] = {give = 0.0, item = "", n = 0, take = 0.0, pacts = [{hostile = "peace", neutral = "trade", friend = "aid"}[mood]], foe = -1}; f.balance()
## So many debts of that house, and one envoy there or none: job "" or a key of Data.ENVOYS.jobs. What the host's part keeps is set, so that its next word says the same.
func _envoys(s: Sim, house: int, owed: int, job := "") -> void:
	var part = s.parts.envoys; part.out = {} if job == "" else {house: {job = job, foe = (house + 1) % 4 if job == "sow" else -1, left = 1372.0, caught = 0.0}}; part.owed = [0, 0, 0, 0]; part.owed[house] = owed
	w.feature("envoys").state(part.state())
## A matter of that house, or none: kind "greeting", "goods", "talents", "tribute" or "side", of so much. A side is claimed from its rival. What the host's part keeps is set, so that its next word says the same.
func _demand(s: Sim, house: int, kind: String, many := 0) -> void:
	var part = s.parts.demands; part.matter = {} if kind == "" else {id = part.ids + 1, kind = kind, house = house, left = 512.0 if kind == "greeting" else 872.0, item = Data.HOUSES[house].wants[0] if kind == "goods" else "", n = many, warned = false}
	if kind == "side": part.matter.foe = Wrath.rival(house); part.matter.field = s.parts.feuds.owner.find(Wrath.rival(house))
	part.ids += 1; w.feature("demands").state(part.state()); w.feature("demands").step(1.0)   # faded in
## `--shot parley`: the window of the houses. `--house 0,1,2,3` takes one picture each, `--mood hostile`, `neutral` or `friend`, `--offer` lays their offer on the table,
## `--down` has the captain defeated, `--matter greeting`, `goods`, `talents`, `tribute` or `side` has the house ask something, `--act speak,yes` catches him in those gestures, `--at` seconds into one.
## `--envoys` shows your envoys, `--job court`, `learn` or `sow` with one away, `--debt N` has the house owe so many.
func _parley() -> void:
	var s := Net.sim; var p := w.player; cam = p.cam; p.control = false; p.camera_owned = false; p.pos = w.terrain.at(Vector2(10, 262)); cam.fov = 60; cam.look_at_from_position(w.terrain.at(Vector2(60, 235)) + Vector3.UP * 2.0, w.terrain.at(Vector2(-40, 300)) + Vector3.UP * 2.0)
	w.hud.visible = false; for i in 8: await get_tree().process_frame
	var back := CanvasLayer.new(); back.layer = 1; add_child(back); var pic := TextureRect.new(); pic.set_anchors_preset(Control.PRESET_FULL_RECT); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_SCALE; back.add_child(pic)
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; pic.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	get_viewport().disable_3d = true; w.hud.visible = true; w.set_process(false); var f: Feature = w.feature("parley"); var out := String(a.out).trim_suffix(".png")
	for h in String(a.get("house", "0")).split(","):
		var house := int(h); var mood := String(a.get("mood", "neutral")); _parley_state(s, house, mood, a.has("offer"), a.has("full"), a.has("war")); s.parts.caravan.camps = maxi(1, s.parts.caravan.camps); _demand(s, house, String(a.get("matter", "")), 120)
		if a.has("debt") or a.has("envoys"): _envoys(s, house, int(a.get("debt", 0)), String(a.get("job", "")))
		if a.has("down"): f.told.down = [house]; if s.parts.keep.list.size() > house: s.parts.keep.list[house].fallen = true
		for act in String(a.get("act", "hear")).split(","):
			f.said = ""; w.hud.close(); f._turn_to(house); w.hud.open("parley")
			for x in w.hud.toasts.get_children(): x.queue_free()
			if a.has("ask"): f.ask_war(true)
			if a.has("envoys"): w.feature("envoys").foe = (house + 2) % 4; f.envoys(true)
			if act != "hear": f.answer({yes = "yes", no = "no", threat = "broken", speak = "offer"}[act])
			elif not a.has("war"): f.stage.gesture("hear")
			for i in int(float(a.get("at", "0.9" if act != "hear" else "1.6")) * 30.0): RenderingServer.render_loop_enabled = false; f.step(1.0 / 30.0); await get_tree().process_frame
			RenderingServer.render_loop_enabled = true; for i in 3: await get_tree().process_frame
			for x in w.hud.toasts.get_children(): x.free()
			if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%d_%s.png" % [out, house, act])
			print("SHOT parley %d %s" % [house, act])
	get_tree().quit()
## Rubble of many kinds, the most a list of it takes up.
func _rubble_for_ui() -> void:
	var rows := []; var n := 0
	for k: String in ["wall", "door", "panel", "belt1", "smelter", "assembler", "turret", "harpoon", "turbine", "generator", "refinery"]:
		@warning_ignore("integer_division")
		for i in 1200 if k == "belt1" else 3: rows.append([k, Vector2i(n % 60, 60 + n / 60), 0, "", "", Vector2(n % 60, 60 + n / 60) * Data.TILE]); n += 1
	w.feature("damage").take([rows, []])
## The page of the ledger after ten minutes of the factory, with the row of plates open and some fires out of ore.
func _ledger_page(s: Sim) -> void:
	var dry := true   # one fire is left without ore, so that a machine stands still
	for p in s.fac.of("port"): if p.filter == "ore_fe": s.storage.ore_fe = 5800; if dry: s.fac.set_filter(p, "ore_cu"); dry = false
	for n in 6000:
		s.fac.tick(Data.TICK)
		if n % 10 == 0: s.parts.ledger.tick(1.0); s.parts.ledger.second()
	w.hud.open("stores"); var f := w.feature("ledger"); await get_tree().create_timer(1.6).timeout
	f.toggle(Data.IDX.plate); await get_tree().create_timer(0.6).timeout; for x in w.hud.toasts.get_children(): x.queue_free()
## The page of what stands still: every cause there is, some of them for many machines, or none at all.
func _idle_page(some: bool) -> void:
	w.stuck = {}; var n := 0; if not some: return
	for b: Factory.B in w.fac.machines:
		var why := 0
		match b.kind:
			"crafter": why = [Data.IDX.ore_fe, -1, Data.IDX.wire, Data.IDX.ore_fe, 0, -3, Data.IDX.gear][n % 7]
			"miner": why = [-1, -2, 0][n % 3]
			"burner": why = Data.IDX[b.def.burn]
			"port": why = -4 if n % 2 else 0
		if why: w.stuck[b.id] = why
		n += 1
func _ui() -> void:
	if a.has("room"):   # a window without a screen has no size, so the test says how much room there is
		var z: PackedStringArray = a.room.split("x"); var wi := get_window(); wi.content_scale_factor = 1.0; wi.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE; wi.content_scale_size = Vector2i(int(z[0]), int(z[1])); await get_tree().process_frame; print("ROOM ", w.hud.root.size)
	var p := w.player; var h = w.hud; var s := Net.sim; cam = p.cam; p.control = false; p.camera_owned = false; p.pos = w.terrain.at(Vector2(10, 262)); var e := w.terrain.at(Vector2(60, 235)) + Vector3.UP * 2.0; cam.fov = 60; cam.look_at_from_position(e, w.terrain.at(Vector2(-40, 300)) + Vector3.UP * 2.0); p.yaw = 0.9; h.visible = false
	var sheet := CanvasLayer.new(); sheet.layer = 1; add_child(sheet); var pic := TextureRect.new(); pic.set_anchors_preset(Control.PRESET_FULL_RECT); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.stretch_mode = TextureRect.STRETCH_SCALE; sheet.add_child(pic)
	if a.has("bg"): pic.texture = ImageTexture.create_from_image(Image.load_from_file(a.bg))
	elif DisplayServer.get_name() == "headless": pass
	else: for i in 20: await RenderingServer.frame_post_draw
	if not a.has("bg") and DisplayServer.get_name() != "headless": pic.texture = ImageTexture.create_from_image(get_viewport().get_texture().get_image())
	get_viewport().disable_3d = true; h.visible = true; w.set_process(false); s.contracts = [{house = 0, item = "refined", n = 120, pay = 2600.0, left = 1500.0, on = false}, {house = 2, item = "canned", n = 40, pay = 3900.0, left = 700.0, on = true, got = 14}]; s.goals = [["buy", "behemoth", "Ilyra"], ["build", "reactor", "Sabri of the long river"], ["tech", "blade3", "Ada"], ["build", "turret", "Ada"]]; s.hoard = {plate = 300, gear = 80}; s.rep = [64.0, -72.0, -12.0, 0.0]; var wr: Wrath = s.parts.wrath; wr.last = [["filled", 10], ["stronghold", -12], ["rival", int(Data.BONDS.rival)], ["captain", 38]]; wr.truce[3] = 10740.0; wr.dear[0] = 7200.0
	var eye := cam.global_transform
	var todo := [[1, "W".repeat(60), Vector2(-240, 180), "Ilyra", [w.my_stat()[1], "Sabri of the long river"], true, 0.0, ""], [2, "Bring plates and a cable to the old harvester by the river", null, "Ada", [w.my_stat()[1]], true, 0.0, ""], [3, "Mine sapphire", Vector2(300, -260), "Tahn", [w.my_stat()[1]], true, 0.0, ""], [4, "Raise a second wall", Vector2(60, 420), "Ada", [], false, 0.0, ""], [5, "Water the fig tree", null, "Tahn", ["Tahn"], false, 90.0, "Tahn"]]
	for q in (UI_WINDOWS.keys() if a.has("reach") else UI_VIEWS + UI_WINDOWS.keys()):
		if a.has("only") and not q in String(a.only).split(",") or q == "rules" and Data.RULES.is_empty(): continue
		Stage.rich(s); s.raid_t = Data.WRATH.never; s.objective = Data.OBJECTIVES.size() - 2; Settings.profile.tips = h.GAUGES.keys(); s.spice.nat.extracted = s.spice.reserve * 0.062; s.fac.gen = 640.0; s.fac.draw = 512.0; s.fac.sat = 1.0; s.threat = 38.0; s.raid = {}; var m := w.my_stat(); m[2] = 100.0; m[3] = {raw_spice = 26}; m[5] = 60.0; m[6] = 74.0; m[4] = 0.0; p.weapon = 0; p.builder.build = ""; p.target = {}; p.vehicle = 0; p.dead = false; h.machine = null; w.feature("gestures")._shut(); var secs := 0.7; Online.world = {id = "ui", name = "The Long River", code = "KQ7M-2XHD", mine = true, locked = true} if q.ends_with("_online") else {}; Online._people = {2: "a", 3: "b", 4: "c"}; Account.state = "in" if q == "invite_in" else "out"   # not a world to which nobody comes: there the serpent's step is done at once and a deed slides in
		Settings.v.hud = int(q == "full"); Settings.profile.used = {}; h._sit = ""; h._why_t = 0.0   # somebody who knows the keys and the step he is at
		if not q in ["spawn", "early"]: for k in ["build", "research", "market", "map", "stores", "dye", "overview", "tablets", "swap", "plant"]: Settings.profile.used[k] = Settings.LEARNT
		w.feature("tasks")._take([] if q in ["spawn", "early", "tasks_none"] else todo.duplicate(true))
		match q:
			"scrolls", "scrolls_open", "map_scrolls": s.parts.scrolls.second(); w.feature("scrolls").take(_scroll_word(q == "scrolls_open")); h.open("map" if q == "map_scrolls" else "scrolls")
			"workshop", "workshop_hidden", "workshop_gear":   # the armoury with the most there is to show, then with next to nothing
				var all: bool = q != "workshop_hidden"; Armoury.page = int(q == "workshop_gear"); Armoury.pick = "gideon" if all else "abishai"; Armoury.mark = "lightning" if all else "bed"
				s.parts.arms.rows[m[1]] = {own = {sword = [5, ["frost", "water"]], gideon = [3, ["lightning", ""]], fang = [2, ["", ""]]}, hold = ["gideon", "fang"], have = ["frost", "water", "lightning", "coal", "step"]} if all else {own = {sword = [1, ["", ""]]}, hold = ["sword", ""], have = []}
				w.feature("arms").rows = {m[1]: s.parts.arms.row(m[1])}
			"spawn", "early": s.techs.clear(); s.storage.clear(); s.credits = 0.0 if q == "spawn" else 412.0; s.level = 0; s.objective = 0 if q == "spawn" else Data.step("miner"); s.spice.nat.extracted = 0.0 if q == "spawn" else 640.0; s.threat = 0.0; s.fac.gen = 0.0; s.fac.draw = 0.0; m[3] = {}; m[6] = 100.0 if q == "spawn" else 62.0; m[5] = 0.0; secs = 1.4   # the finished step says so for 1.1 s, then the next slides in
			"armed": p.weapon = 1; m[2] = 44.0; m[5] = 25.0; m[6] = 13.0; m[3] = {raw_spice = 100}; s.threat = 91.0; s.fac.sat = 0.5; s.fac.gen = 300.0
			"more": Net.online = true; Pad.on = true; Pad._down = {back = "more"}; Pad.changed.emit()   # View held, with friends: the longest line of keys
			"sword", "jaw": p.control = true; p.grounded = true; p.weapon = 1 if q == "sword" else Figures.JAWBONE   # with every key these rows can have
			"place", "place_calm", "place_no": p.builder.build = "refinery"; p.builder.why = "Something is in the way" if q == "place_no" else ""
			"hang": var f := _tablet(); f.hang(1); f._cost = {plate = 183, wire = 99999}; f._red = 13; f._show_card(); f._card.visible = true
			"tablets": _tablet().back_left = 14.0; _plans(); s.storage.clear()   # with plans on top, at their widest: long names, and every good lacking
			"law", "law_none", "law_full", "law_change": var f := w.feature("law"); Stage.laws(s, {law = 4, law_none = 0, law_full = 10, law_change = 10}[q]); f.on("law", [s.parts.law.laws.map(func(l): return [l[0], l[1], "W".repeat(20)]), [2, 5]]); f._at = 7 if q == "law_change" else 0; f._r = f.laws[6][1].duplicate() if f._at else []
			"tablets_name": _tablet()._new = Rect2i(8, 12, 25, 8)
			"harbour", "harbour_load", "harbour_haggle", "harbour_new", "harbour_none":
				Ships.set_process(false); if s.fac.count.get("harbour", 0) == 0: var b := s.fac.add("harbour", Vector2i(p.p2() / Data.TILE) + Vector2i(3, 0), 0); s.construction.recount(); s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""], 0)
				Stage.trade(s); var harbour: Harbour = s.parts.harbour; if q == "harbour_new": harbour.known.merge({friends = [], voyages = []}, true); harbour.lying = {}; harbour.yard = {}
				if q == "harbour_none": harbour.known = {}; harbour.trouble = "sign_in"; harbour.lying = {}; harbour.yard = {}
				harbour.tell(); w.feature("harbour").state(harbour.state())
			"tablets_none": w.feature("tablets").heads = []
			"market_none": s.storage.clear(); s.glut.clear(); w.st = s.views.slow_state()
			"tablets_shelf", "tablets_shelf_none": _shelf_staged(q == "tablets_shelf_none")
			"away": w.feature("away").rehearse(true); for x in h.toasts.get_children(): x.queue_free()
			# `rest`: it began a while ago, so its great words are gone when a game is on
			"games", "games_call": s.parts.sabbath.phase = "rest"; s.parts.sabbath.time_left = 247.0; w.feature("sabbath").rest = 247.0; s.join(2, "Ilyra"); w.feature("games").best = {m[1]: 47.3}
			"game", "count", "seek": s.parts.sabbath.phase = "rest"; s.parts.sabbath.time_left = 247.0; w.feature("sabbath").rest = 247.0; s.join(2, "Ilyra")
			"blessed": s.parts.sabbath.till = s.day() + 6
			"drive": for x in w.ents.view.values(): if x.kind == "harvester": p.vehicle = x.id
			"lift": for x in w.ents.view.values(): if x.kind == "airlifter": p.vehicle = x.id
			"voices", "crew", "crew_online": for i in 3: s.join(2 + i, ["Ilyra", "Tahn", "Sabri of the long river"][i])
			"living": s.parts.land.fix(1.0)
			"withered": s.parts.land.fix(0.0)
			"prompt": p.target = {use = "stores", text = "Open the stores"}
			"reins": p.on = _staged(0); p.seat = 8
			"chariots", "chariots_new", "chariots_stop", "chariots_none", "chariots_full", "chariots_idle", "chariots_copy", "chariots_shared": _staged(["chariots", "chariots_new", "chariots_stop", "chariots_none", "chariots_full", "chariots_idle", "chariots_copy", "chariots_shared"].find(q))
			"fruit": s.parts.fruit.plant(); s.parts.fruit.hang = ["discernment", "toil", 2]; p.target = {by = "fruit", use = "bite", text = "Eat (hold)"}
			"curses": p.weapon = 1; m[2] = 44.0; m[3] = {raw_spice = 100}; s.parts.fruit.curses = {toil = 1187.0, shame = 640.0, sweat = 59.0}
			"fed": p.weapon = 1; m[2] = 44.0; m[3] = {wheat = 100}; s.parts.fruit.curses = {toil = 1187.0, shame = 640.0, sweat = 59.0}; s.parts.farm.fed = {m[1]: 1650.0}; p.target = {use = "feast", text = "Join the feast", cost = Data.FEAST.cost}
			"tend": p.target = {use = "tend", text = "Harvest 48 grapes   nothing grows on withered land"}   # the longest there is
			"carried": p.target = {text = "{jump} break free from " + "W".repeat(24), bar = 0.5}   # no name is longer
			"wade":   # the usual row at its longest, and one key more
				p.control = true; p.grounded = true
				for x: Factory.B in w.fac.all.values(): if x.kind == "belt" and not w.feature("carry")._wet(p.pos): p.pos = w.terrain.at(x.center()); w.pool.anew(); for i in 4: w.pool.update(0.05, p.pos)
		if q in ["damage", "map_damage", "report"]: _rubble_for_ui()
		w.obj = [s.objective, 0.0]
		await get_tree().create_timer(0.6).timeout
		h._step = -1; w.feature("wings").gauge.visible = false; h.refresh(); h._show_known(true)   # nothing stays up from the situation before
		h._why_t = h.WHY if q in ["spawn", "early"] else 0.0; h._unfold()
		if q == "place_calm": h._sit_t = -h.FADE; h._hint()
		match q:
			"omen": s.storm_t = 42.0; s.clock = 0.42
			"signs":
				var n := 0; w.stuck = {}; var keys := ["ore_fe", "plate", "gear", "water", "raw_spice", "wire", "fuel", "circuit"].filter(func(k): return Data.ITEMS.has(k)); for b in w.fac.machines: w.stuck[b.id] = Data.KEYS.find(keys[n % keys.size()]) if n % 5 < 4 else -1; n += 1
				var near: Vector2 = w.fac.machines[0].center(); for b in w.fac.machines: if b.type == "smelter": near = b.center()
				eye = cam.global_transform; cam.look_at_from_position(w.terrain.at(near + Vector2(9, 16)) + Vector3.UP * 9.0, w.terrain.at(near) + Vector3.UP * 1.0)
			"captions": Settings.v.captions = true; Sfx.play("wormsign", p.pos + Vector3(30, 0, 0)); Sfx.play("horn"); Sfx.play("raven", p.pos + Vector3(-8, 0, -20)); w.feature("captions").step(0.01)
			"gestures": p.control = true; p.grounded = true; var f := w.feature("gestures"); f.command("gesture"); f.chosen = 0; f.ring.queue_redraw()
			"toasts": h.toast("Not enough water in your stores", "bad"); h.toast("Contract delivered. House of Pison pays ◎ 3,900", "good"); secs = 0.5
			"deed": h.ach_busy = false; h.ach_q = []; s.time = 9999.0; await get_tree().create_timer(0.6).timeout; h.achievement("first_harvester")
			"console", "console_small":
				Con.deaf = false; Con.wipe(); Con.place = Rect2(40, 60, 1, 1) if q == "console_small" else Rect2(); Con.open(); Con.run("cvarlist"); var v = Con.view; v._line("c"); v._ask()
				if q == "console_small": v._rows = [["voice_enable", "Open microphone"], ["engine_no_focus_sleep_and_longer_than_any", "Exclusive fullscreen"], ["cl_firstperson_vehicle", "1"], ["condump", ""]]; v._put_list()   # below the title, or it would rightly be over that
			"tip": h.r_pack.visible = true; h.vit.visible = true; h._tips.append(["pack", h.GAUGES.pack[1] % w.pack_max(), h.r_pack]); h._say()
			"warn": s.raid = {house = 0, state = "warn", t = 42.0, ang = 0.0, budget = 3, lost = 0, n = 0}; h.warn("raid", [0]); secs = 1.4
			"raid": s.raid = {house = 2, state = "on", t = 0.0, ang = 0.0, budget = 3, lost = 0, n = 7}
			"frogs", "locusts", "darkness", "blood": s.parts.plagues.begin(q); s.parts.plagues.now.wood[s.players[1].name] = 20; secs = 1.2   # with wood it is the longest line there is
			"worm": s.threat = 100.0; h.warn("serpent"); secs = 1.4
			"rank": h.prophecy(9); secs = 1.4
			"dead", "dead_silent": p.dead = true; m[2] = 0.0; m[4] = 7.0; if q == "dead_silent": Net.quiet = 99.0
			"chat": h.toast("Ilyra   The harvester is full, I bring it home", "chat"); h.toast("Tahn   Serpent at the second field", "chat"); h._chat(true); h.chat.text = "On my way"
			"demand": _demand(s, 1, "goods", 99999)
			"demand_side", "demand_tribute": _demand(s, 1, q.trim_prefix("demand_"), 99999999)
			"ask", "work_on": w.on_message("vote", ["ui", Sabbath.question() if q == "ask" else Sabbath.work_on(), ["Yes", "No"], 45.0, true]); w.feature("votes").step(9.0)
			"rain_ask": w.on_message("vote", [Flood.KEY, "%s asks: shall the rain come?" % "W".repeat(20), ["Let it rain", "Not yet"], 60.0, true]); w.feature("votes").step(9.0)
			"covenant": var l := Data.COVENANTS.keys(); l.sort_custom(func(x, y): return Data.COVENANTS[x].say.length() > Data.COVENANTS[y].say.length()); w.feature("flood")._vows = l.slice(0, 3); w.on_message("vote", [Flood.VOW, "What shall be the covenant?", l.slice(0, 3).map(func(k): return Data.COVENANTS[k].name), 30.0, true]); w.feature("votes").step(9.0)
			"vote", "voted", "votes":
				w.on_message("vote", ["ui", Data.GOAT.ask, ["Ilyra", "Tahn", "Bartholomew the Meek", "Nobody"] if q != "votes" else ["Ilyra", "Tahn", "Bartholomew the Meek", "Ruth", "Obadiah", "Noah", "Esther", "Dorcas", "Nobody"], 30.0, true]); w.feature("votes").step(9.0)
				if q == "voted": w.feature("votes")._choose(2)
				elif q == "votes": w.on_message("vote_end", ["ui", 2, [["Ilyra", 2], ["Tahn", 2], ["Bartholomew the Meek", 0], ["Ruth", 2], ["Obadiah", 2], ["Noah", 8], ["Esther", 8], ["Dorcas", 0]]])
			"crew", "crew_online": Net.pings = {2: 40, 3: 180, 4: 620}; for x in h.toasts.get_children(): x.queue_free()
			"games": for x in h.toasts.get_children(): x.queue_free()
			"game", "count", "seek", "games_call":
				var f := w.feature("games"); var id: String = {game = "race", count = "derby", seek = "hide", games_call = "race"}[q]; w.on_message("game", [{id = id, phase = {game = "run", games_call = "call"}.get(q, "set"), left = {game = 90.0, seek = 17.0, games_call = 14.0}.get(q, 2.8), spot = Vector2.ZERO, seeker = [1], who = [[2, 0, false]] + ([[1, 3, false]] if q != "games_call" else [])}])
				for x in h.toasts.get_children(): x.queue_free()
				if q == "game": f._times.assign([4.0, 9.0, 15.0]); f._t = 21.4; f.use({}); f._hold = 0.6
				if q != "games_call": f._draw(true); f._go(true, 0.0); p.target = {}
			"reading": h.toast("Tahn joined the crew"); await get_tree().process_frame; tale("reading"); w.feature("chronicles").step(0.01); w.feature("chronicles").step(1.0)
			"dream":
				s.parts.caravan.camps = maxi(1, s.parts.caravan.camps); for x in h.toasts.get_children(): x.free()   # the merchants come without a word
				var y := w.feature("years"); _years("told", "W".repeat(24), _riddling()); y.on("dream", [y.goods, y.signs]); y.step(0.01); y.step(2.0)
			"famine": _years("lean", "W".repeat(24), _riddling()); w.st = s.views.slow_state()
			"voices": Voice.staged = [[1, 0.12, true], [2, 0.08, false], [3, 0.15, true], [4, 0.03, true]]
			"fruit": w.feature("fruit").use(p.target); w.feature("fruit").hold = 0.8; w.feature("fruit").step(0.001); await get_tree().process_frame; w.feature("fruit").step(0.0)
			"curses", "fed": w.feature("fruit").step(0.01); w.feature("farm").step(0.01)
			"naming": w.feature("beasts")._open("hart"); w.feature("beasts")._left = 31.0; w.feature("beasts")._look_after(0.01); w.feature("beasts").edit.text = "W".repeat(24)
			"taming": var f := w.feature("beasts"); f._tamer.visible = true; f._tamer.value = 0.6; p.target = {use = "", text = "W".repeat(24) + "   {kneel} beside it with 5 raw manna"}; if OS.get_environment("ABROAD"): p.target.text = "שועל קטן   {kneel} beside it with 5 raw manna"; w.on_message("named", ["fox", "حمامة السلام", "מרים", "מרים", 3])
			"blessed": await get_tree().process_frame; w.feature("sabbath").step(0.0)
			"slow_line": var line: Feature = w.features.wire; line._t = -INF; line.feel(640, 0.0)
			"silent": Net.quiet = 99.0; h.toast("Tahn   Serpent at the second field", "chat"); p.target = {use = "stores", text = "Open the stores"}
			"finale": h.finale({made = {plate = 90210}, time = 180000.0, earned = 7.2e7, kills = 412}); secs = 4.0
			"report": w.on_message("damage", [{wall = 118, smelter = 24, belt1 = 260, turret = 16, assembler = 3, turbine = 2}, {plate = 98000, steel = 12400, gear = 310, circuit = 96, wire = 4000, motor = 12}])
		if q.begins_with("parley"): _parley_state(s, 1, "friend" if q == "parley_offer" else "neutral", q == "parley_offer", q != "parley_war" and q != "parley_ask", q == "parley_war"); s.parts.caravan.camps = maxi(1, s.parts.caravan.camps)
		if q.begins_with("parley_envoy"): _envoys(s, 1, Data.ENVOYS.owed, "sow" if q == "parley_envoy_busy" else ""); s.credits = 0.0; w.st.credits = 0.0
		if q in ["parley_greet", "parley_demand"]: _demand(s, 1, "greeting" if q == "parley_greet" else "goods", 99999999)
		if q in ["parley_side", "parley_tribute"]: _demand(s, 1, q.trim_prefix("parley_"), 99999999)
		if a.has("reach"): Pad.on = true; Pad.changed.emit()
		if UI_WINDOWS.has(q):
			var i: int = UI_WINDOWS[q]; h.pages.build.cat = i; h.pages.market.tab = i; h.pages.settings.tab = i; h.pages.stores.tab = {ledger = 1, marks = 2, idle = 3, idle_none = 3}.get(q, 0)
			if q in ["crafter", "port", "living", "withered"]:
				for b in w.fac.machines: if b.type == {crafter = "assembler", port = "port"}.get(q, "smelter"): h.machine = b
				h.open("machine")
			elif q in ["eye", "parting", "meeting", "power"]:   # five goods, a side that is first, and what the defence draws
				var fl := w.feature("flow"); for b: Factory.B in w.fac.all.values(): if b.kind == {eye = "sorter", parting = "splitter", meeting = "belt", power = "turret"}[q] and (q == "power" or q == "eye" or fl.forks(b)): h.machine = b; break
				if h.machine: h.machine.filter = {eye = "!refined,residue,steel,feed,essence", parting = "1", meeting = "2", power = ""}[q]; h.open("machine")
				else: print("UI %s: nothing of the kind stands here" % q)
			elif q == "refiner":   # a refiner's fire: the usual recipes, the written ones, and under one the usual way elsewhere
				for id in ["cast_gear", "iron_wire"]: s.techs[id] = true; if not id in w.st.techs: w.st.techs.append(id)
				for b in w.fac.machines: if b.type == "smelter": h.machine = b
				h.open("machine")
			elif q == "writings":   # what the scriptorium teaches under Swords into plowshares, the last of them not yet for this rank. The host says so itself, or its next word takes them away again
				var was := [s.covenant, w.st.level]; s.covenant = "swords"; w.st.level = 5; w.feature("writings").state(s.parts.writings.state()); h.open("research")
				for frame in 30: await get_tree().process_frame
				for l: Label in h.win.find_children("*", "Label", true, false): if l.text == "Writings": h.scroller.ensure_control_visible(l.get_parent().get_child(l.get_index() + 1))
				s.covenant = was[0]; w.st.level = was[1]; for x in h.toasts.get_children(): x.queue_free()
			elif q == "ledger": await _ledger_page(s)
			elif q in ["idle", "idle_none"]: _idle_page(q == "idle"); h.open("stores")
			elif q == "marks": w.feature("alerts").limits = {plate = [2000, -1], wire = [-1, 1000]}; Settings.profile.pins = ["plate", "wire", "sand"]; h.open("stores"); w.feature("alerts").limits.sand = [90000, 99999]
			elif q == "map_feud": var d: Feuds = s.parts.feuds; d.owner[4] = 1; d.fight = {attacker = 0, defender = 1, field = 5, left = 90.0, side = -1}; w.feature("feuds").state(d.state()); h.open("map")
			elif q == "map_damage": h.open("map")
			elif q == "map_land": Settings.v.map_turn = true; h.open("map"); h.chart.find(p.p2()); w.feature("land").light(true)   # closer and turned
			elif q == "map_idle": _idle_page(true); Settings.profile.hidden = []; h.open("map"); h.chart.zoom = 7.0; h.chart.at = w.fac.machines[0].center(); h.chart.fit()
			elif q == "map_fertile": h.open("map"); w.feature("fertile").light(true)
			elif q in ["orders", "orders_none"]:
				var f := w.feature("orders"); if q == "orders_none": s.techs.erase("autopilot")
				else: s.ents.values().map(func(x): x.auto = x.kind == "harvester"); var l: Array = f.fleet(); s.parts.orders.shut = [1, 4]; s.parts.orders._count(); s.parts.orders.of = {l[0].id: [5, f.pads()[0].id if f.pads() else 0]}
				h.open("orders")
			elif q in ["tasks", "tasks_none"]: Net.online = true; h.open("tasks"); Net.online = false
			elif q == "task_sheet": h.open("tasks"); w.feature("tasks").ask(1)
			elif q == "task_plate": h.open("map"); w.feature("tasks").peek(1)
			elif q == "task_pick": w.feature("tasks").pick({id = 0, text = "Mine sapphire", at = null})
			elif q.begins_with("pin"):
				var f := w.feature("pins"); if q != "pins_none": f.rows = [[1, Vector2(-240, 180), "Sapphire", "dig", false, "Ilyra", false], [2, Vector2(300, -260), "W".repeat(24), "warn", false, "W".repeat(24), false], [3, Vector2(60, 420), "", "eye", true, w.my_stat()[1], true]]; f.follow = 2
				h.open("map" if q == "pin_plate" else "pins"); if q == "pin_plate": Net.online = true; f.ask(Vector2(300, -260), 3); Net.online = false
			elif q.begins_with("wiki"):
				WikiView.here = {wiki = ["factory", "from-ore-to-living-water", ""], wiki_table = Wiki.about("building", "catapult"), wiki_found = ["movement", "", ""]}[q]; h.open("wiki"); if q == "wiki_found": var v: WikiView = w.feature("wiki").view; v._find.text = "hold space"; v._look("hold space"); v._first()
			elif q == "chronicles": tale(q); h.open(q)
			elif q == "callings":   # at its widest: seven others of one calling with long names, and away from every bed
				var f := w.feature("callings"); var were: Array = w.st.players; w.st.players = [m] + range(2, 9).map(func(k): return [k, "W".repeat(24), 100.0, {}, 0.0, 0.0, 100.0, 0]); f.mine = ["scribe", {scribe = 100.0, smith = 400.0, pilot = 90.0}, 0.0]; f.crew = {}; for k in range(2, 9): f.crew[k] = ["shepherd", 3]
				h.open(q); w.st.players = were
			elif q == "tidings":
				Tidings.lines.clear(); for n in [["Contract delivered. House of Pison pays ◎ 3,900", "good"], ["Serpent", "worm", Vector2(140, -60)], ["%s approaches. \"%s\"" % [Data.HOUSES[0].name, Data.HOUSES[0].motto], "raid", Vector2(0, 215)], ["The wind turns. A whirlwind comes in a minute", "worm"], ["Not enough water in your stores", "bad"], ["Research complete: %s" % Data.TECHS.values()[3].name, "good"], ["%s   %s" % ["W".repeat(24), "the serpent took the harvester by the river, bring plates and a cable " + "M".repeat(60)], "chat"], ["A raven cries out. A serpent is under you", "bad"]]: w.feature(q).callv("put", n)
				for n in 3: w.feature(q).put("Not enough iron plate", "bad")
				h.open(q)
			elif q in ["set_pad", "set_asks"]:   # the page of the keys for a controller, and with a key that is taken
				Pad.on = q == "set_pad"; Pad.changed.emit(); h.open("settings"); var page: KeysPage = h.win.find_children("*", "KeysPage", true, false)[0]; if q == "set_asks": page._choose("use", KEY_W); await get_tree().process_frame; h.scroller.ensure_control_visible(page.rows.use.note)
			elif q in ["flood", "flood_raft"]:
				var f := w.feature("flood"); f.now = Flood.RAIN; f._id = 77; p.on = 77; f.page_.rehearse(true); f.offer = f.offer.map(func(o): return [o[0], o[1], o[2], "W".repeat(24) if o[1] in ["beast", "tablet"] else o[3], o[4]]) + range(9).map(func(k): return ["flood", "beast", str(k), "SERPENT %d" % k, "beast_lamb"])
				if q == "flood_raft": f.have = {}; f.rows = f.rows.slice(0, 3); f.rows[0] = ["beast", "W".repeat(24), "beast_lamb", "W".repeat(24), "beasts", "lamb"]
				h.open("flood"); for k in 3: await get_tree().process_frame
			elif q in ["temple", "temple_done"]:
				var f := w.feature("temple"); f.page_.rehearse(true); m[3] = {gear = 26}; if q == "temple_done": f.stage = 7; f.given = Data.TEMPLE.gifts.keys()
				h.open("temple")
			elif q == "beasts": var f := w.feature("beasts"); f.given = {lamb = ["Kevin", "Ilyra", 2], hart = ["Bucky", "Tahn", 3], raven = ["SERPENT", "Sabri of the long river", 12], fox = ["שועל קטן", "מרים", 3], dove = ["حمامة السلام", "يوسف", 4], ass = ["W".repeat(24), "W".repeat(24), 4000]}; f.mine = [7, "ass"]; h.open(q)
			else: h.open(UI_OF.get(q, q))
			if q == "tablets_shelf": var f := w.feature("tablets"); f._moving = f.shelf.all()[0].file; h.rebuild()
			if q in ["harbour_load", "harbour_haggle"]:
				var f := w.feature("harbour"); f._go(f.friends[0].id if q == "harbour_load" else f.voyages[0].id); f.left = {plate = 300, wire = 150, gear = 40}; f.right = {steel = 100}; h.rebuild()
			if h.tab == "likeness": p.vehicle = 0; h.cur.glass.look = Look.any(i); h.cur.glass.look[Look.TRIM] = 3; h.cur.glass.look[Look.CLOAK] = 1; h.cur.glass.go(i)   # with every row there can be
			h.pages.market.tab = i; if h.tab == "market": h.rebuild()
			if q == "build_found": Settings.profile.favourites = ["belt1", "miner", "smelter", "assembler", "", "panel", "", "statue"]; h.open_shelf().edit.text = "st"; h.open_shelf().look("st")
			elif q.begins_with("recipes"): w.feature("recipes").choose({recipes_long = "elixir", recipes_spoil = "shroud"}.get(q, "motor"))
			if q == "build" and a.has("tip"):   # the note on one card, as a controller shows it
				var d: Dictionary = Data.BUILDINGS[a.tip]; h.pages.build.cat = Data.CATS.find(d.cat); h.rebuild(); await get_tree().process_frame; Pad.on = true; Pad.changed.emit()
				for frame in 60:   # cards are made a few at a time, and the highlight takes the first by itself
					await get_tree().process_frame; for b: Button in h.win.find_children("*", "Button", true, false): if b.tooltip_text == Data.about(a.tip, w.covenant) and Pad.at != b: Pad.focus(b)
			elif q == "research" and a.has("tip"):   # down to one card of the list
				for frame in 60:
					await get_tree().process_frame; for l: Label in h.win.find_children("*", "Label", true, false): if l.text == Data.TECHS[a.tip].desc: for sc in h.win.find_children("*", "ScrollContainer", true, false): if sc.is_ancestor_of(l): sc.ensure_control_visible(l.get_parent())
		if q == "parley_ask": w.feature("parley").ask_war(true)
		if q.begins_with("parley_envoy"): w.feature("envoys").foe = 3; w.feature("parley").envoys(true)
		await get_tree().create_timer(secs).timeout; if q == "early": await get_tree().create_timer(0.5).timeout   # the goal card is still sliding in
		if q.begins_with("parley"): for x in h.toasts.get_children(): x.free()   # the window is wide: what others say meanwhile is not what is looked at here
		if h.win and h.win.scale.x < 0.899 and not h.tab in ["map", "parley"]: print("UI %s: shrunk to %d %% of its set size" % [q, roundi(h.win.scale.x * 100.0)])   # the interface size has to reach the large windows too
		w.feature("votes").step(0.0); w.feature("damage").step(0.0); for l in [] if a.has("reach") else _misfits(h, h.over if is_instance_valid(h.over) else h.root) if not q.begins_with("console") else _misfits(h, Con.view.root): print("UI %s: %s" % [q, l])
		if UI_WINDOWS.has(q) and h.win and _blank(h.win): print("UI %s: a window without any letters" % q)
		if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % q); print("SHOT ui ", q, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		if a.has("reach") and h.win: await _dpad(q)
		if q.begins_with("console"): Con.close(); Con.wipe(); Con.place = Rect2(); p.control = false
		if h.win: h.close()
		if q in ["demand", "demand_side", "demand_tribute", "parley_greet", "parley_demand", "parley_side", "parley_tribute"]: _demand(s, 0, "")
		if q == "map_feud": s.parts.feuds.take({}); w.feature("feuds").state({})
		if q.begins_with("parley"): s.parts.war.take({}); s.parts.parley.pacts = []; s.parts.parley.offers = {}; _envoys(s, 1, 0)   # else a war begins over the windows that follow
		if q.begins_with("tablets_shelf"): var f := w.feature("tablets"); f._tab = 0; f.shelf = Shelf.new(); Shelf.dir = _shelf_was
		if q in ["damage", "map_damage", "report"]: var f := w.feature("damage"); f.take([[], f.rows.keys()]); f.card.visible = false
		if q == "reins": p.on = 0; p.seat = 0
		if q.begins_with("place"): p.builder.build = ""; p.builder.why = ""
		if q in ["flood", "flood_raft", "covenant"]: var f := w.feature("flood"); f.now = Flood.NONE; f._id = 0; p.on = 0; f._vows = []; if q.begins_with("flood"): f.page_.rehearse(false)
		if q in ["temple", "temple_done"]: w.feature("temple").page_.rehearse(false)
		if q in ["scrolls", "scrolls_open", "map_scrolls"]: w.feature("scrolls").take({})
		if q == "covenant": w.on_message("vote_end", [Flood.VOW, -2, []])
		if q in ["chariots_full", "chariots_idle", "chariots_copy", "chariots_shared"]: w.feature("chariots")._asked = 0; w.feature("chariots")._copying = false
		if q == "map_land": w.feature("land").light(false); Settings.v.map_turn = false
		if q == "map_fertile": w.feature("fertile").light(false)
		if q == "withered": s.parts.land.fix(-1.0)
		if q.begins_with("orders"): s.parts.orders.take({})
		if q.begins_with("task"): w.feature("tasks")._pick = {}; w.feature("tasks")._lay_bar()
		if q.begins_with("pin"): w.feature("pins").rows = []; w.feature("pins").follow = 0
		if q in Data.PLAGUE.names: s.parts.plagues.finish(false)
		if q in ["reading", "chronicles"]: var f := w.feature("chronicles"); f._lines.clear(); f.days.clear(); f.pages.clear(); f.step(0.0)
		if q in ["dream", "famine"]: _years("", "", []); w.feature("years")._dream = ""; w.feature("years")._hide()
		if q in ["beasts", "naming", "taming"]: var f := w.feature("beasts"); f.drop(); f._typed.clear(); f.given = {}; f.mine = []; f._tamer.visible = false; p.target = {}; p.control = false
		if q == "fed": s.parts.farm.fed = {}; w.feature("farm").state({}); w.feature("farm").step(0.0)
		if q in ["fruit", "curses", "fed"]: s.parts.fruit.hang = []; s.parts.fruit.curses = {}; w.feature("fruit").state({}); p.target = {}; w.feature("fruit").step(0.0)
		w.feature("tablets").unhang(); w.feature("tablets")._new = Rect2i()
		Net.quiet = -1.0; Voice.staged = []; for i in 3: s.players.erase(2 + i)
		if q == "chat": h._chat(false)
		if q in ["omen", "captions"]: s.storm_t = 900.0; Settings.v.captions = false; w.feature("captions").step(9.0)
		if q == "signs": cam.global_transform = eye; w.stuck = {}
		w.feature("sabbath").rest = 0.0; s.parts.sabbath.phase = ""; s.parts.sabbath.till = 0; w.on_message("game", [{}]); w.feature("games")._draw(false); w.feature("games")._go(false, 0.0); p.control = false
		w.on_message("vote_end", ["ui", -2, []]); w.feature("votes").step(9.0)
		if q == "slow_line": w.features.wire._t = 0.0; w.features.wire._left = 0.0; w.features.wire.feel(-1, 0.0)
		if q == "more": Net.online = false; Pad.on = false; Pad._down = {}; Pad.changed.emit()
		if q == "set_pad" or a.has("reach"): Pad.on = false; Pad.changed.emit()
		for x in h.toasts.get_children(): x.queue_free()
		if "ban_t" in h: h.banner.visible = false
		if is_instance_valid(h.last): h._stay(); p.control = false
	get_tree().quit()
## With --reach: walks the highlight of a controller from where a window begins, every way from everything it gets to, and says what it never got to.
func _dpad(q: String) -> void:
	Pad.on = true; for i in 4: await get_tree().process_frame
	var root := Pad.root(); if root == null or Pad.targets(root).is_empty(): return   # nothing there to get to
	for i in 10:   # a window that is made anew in this very frame has its highlight back in the next
		if not is_instance_valid(Pad.at): await get_tree().process_frame
	if not is_instance_valid(Pad.at): print("UI %s: reach: no highlight" % q); return
	var got := {Pad._way(root, Pad.at): true}; var todo: Array = got.keys()   # by place in the tree: a window may be made anew meanwhile
	var fast := q in ["market", "marks", "set_pad", "set_asks", "set6"]   # long ones: no frame passes where nothing rolled
	while not todo.is_empty():
		var way: Array = todo.pop_back()
		for s: String in Pad.SIDES:
			var c: Node = Pad.root(); for i: int in way: c = c.get_child(i) if c and i < c.get_child_count() else null
			if not c is Control or (c is Slider or c is OptionButton) and Pad.SIDES[s].x != 0.0: continue
			var box := Pad.scroll_of(c); var was := box.scroll_vertical if box else 0; Pad.focus(c); if not fast or box and box.scroll_vertical != was: await get_tree().process_frame
			for i in 40:   # where there is nothing further the list rolls, and then there may be
				var sc := Pad._list(); var y := sc.scroll_vertical if sc else 0; Pad._go(s); if not fast or sc and sc.scroll_vertical != y: await get_tree().process_frame
				if Pad.at != c or sc == null or sc.scroll_vertical == y: break
			if not is_instance_valid(Pad.at): continue
			var to := Pad._way(Pad.root(), Pad.at); if not got.has(to): got[to] = true; todo.append(to)
	root = Pad.root(); var tabs := Pad.tabs()
	for c: Control in Pad.targets(root):
		if not got.has(Pad._way(root, c)) and c.is_visible_in_tree() and not (tabs and tabs.is_ancestor_of(c)) and not (c is BaseButton and c.disabled): print("UI %s: not reached: %s" % [q, _called(c)])
## A control by what it says, or by what stands beside it.
func _called(c: Control) -> String:
	var says: String = c.text if c is Button or c is LineEdit else ""; if c is LineEdit and says == "": says = c.placeholder_text
	var n: Node = c
	while says == "" and n.get_parent() is Control:
		n = n.get_parent(); for l: Label in n.find_children("*", "Label", true, false): if says == "": says = l.text
	return "%s '%s'" % ["Switch" if c is UI.Switch else c.get_class(), says.left(40)]
## What does not fit: plates over each other or off the picture, letters outside their plate, letters over letters. Works without a screen, see tests/ui.sh.
func _misfits(h, at: Control = h.root) -> Array:
	var out := []; var all := Rect2(Vector2.ZERO, h.root.size).grow(13.0); var plates: Array = at.find_children("*", "PanelContainer", true, false).filter(func(c): return c is UI.Plate and c.is_visible_in_tree() and _clearly(c) and not c.is_queued_for_deletion())
	for c: UI.Plate in plates:
		var r := c.get_global_rect(); if not all.encloses(r): out.append("plate off the picture %s in %s" % [r, h.root.size])
		for o: UI.Plate in plates: if o.get_instance_id() > c.get_instance_id() and (at == h.root or not Con.view.list in [c, o]) and r.grow(-2.0).intersects(o.get_global_rect()) and ((not c in [h.banner, h.dead_box] and not o in [h.banner, h.dead_box]) or h.silent in [c, o] and h.dead_box in [c, o]) and not c.is_ancestor_of(o) and not o.is_ancestor_of(c): out.append("plates meet: %s and %s" % [_says(c), _says(o)])
		for q: Control in c.find_children("*", "HBoxContainer", true, false):
			if q.is_in_group("bands") and q.is_visible_in_tree() and (q.size.y > UI.HEAD - 2.0 * UI.AIR + 0.5 or absf((c.get_global_transform().affine_inverse() * q.get_global_transform() * q.size).x - c.size.x + UI.AIR) > 0.5): out.append("not in the middle of its band: %s" % _says(c))
		var mid: Vector2 = h.radar.global_position + h.RC; if at == h.root and h.radar.is_visible_in_tree() and not c.is_ancestor_of(h.radar) and mid.distance_to(mid.clamp(r.position, r.end)) < h.RR: out.append("over the compass: %s" % _says(c))
	var gone := at.get_children().filter(func(g): return g.is_queued_for_deletion())   # a window that was made anew: the old one is away before the next picture, as with the plates above
	var seen := []
	for l: Control in at.find_children("*", "Label", true, false) + at.find_children("*", "Button", true, false) + at.find_children("*", "Control", true, false).filter(func(c): return c is UI.Keys):
		if not l.is_visible_in_tree() or not _clearly(l) or gone.any(func(g): return g.is_ancestor_of(l)) or l.get("text") == "" and l.get_child_count() == 0: continue
		var r := l.get_global_rect(); var sc := l.get_parent(); var holder: Control = null
		while sc and sc != at:
			if sc is UI.Plate and holder == null: holder = sc
			if sc is ScrollContainer: break
			sc = sc.get_parent()
		if sc is ScrollContainer: var b: Rect2 = sc.get_global_rect(); if r.position.x < b.position.x - 1.0 or (sc as ScrollContainer).horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and r.end.x > b.end.x + 1.0: out.append("cut off at the side: %s" % _says(l))
		if sc is ScrollContainer and not (sc.get_global_rect() as Rect2).encloses(r): continue
		if holder and not holder.get_global_rect().grow(1.0).encloses(r): out.append("outside its plate: %s" % _says(l))
		if l is Label and (l as Label).get_line_count() > 1 and (l as Label).get_line_height() + l.get_theme_constant("line_spacing") < l.get_theme_font_size("font_size"): out.append("lines run into each other: %s" % _says(l))
		if l is Label and (l as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and not (l as Label).clip_text: var z := (l as Label).get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, (l as Label).get_theme_font_size("font_size")) * l.get_global_transform().get_scale(); r = Rect2(r.position + Vector2(((r.size.x - z.x) * 0.5) if (l as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else ((r.size.x - z.x) if (l as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else 0.0), 0.0), Vector2(z.x, r.size.y))
		for o in seen:
			if h.banner.is_ancestor_of(l) != h.banner.is_ancestor_of(o[0]) and (h.top.is_ancestor_of(l) or h.top.is_ancestor_of(o[0])): continue   # news slides out from behind the lintel
			elif (o[1] as Rect2).grow(-1.5).intersects(r.grow(-1.5)) and not (o[0] as Node).is_ancestor_of(l) and not l.is_ancestor_of(o[0]): out.append("over each other: %s and %s" % [_says(o[0]), _says(l)])
		seen.append([l, r])
	return out
## Nothing to read below its band: a page that failed to fill, or an empty list without a word.
func _blank(win: Control) -> bool:
	return not (win.find_children("*", "Label", true, false) + win.find_children("*", "Button", true, false)).any(func(c): return c.text != "" and c.is_visible_in_tree() and not _banded(c, win))
static func _banded(c: Node, win: Node) -> bool:
	while c != win and not c.is_in_group("bands"): c = c.get_parent()
	return c != win
func _says(c: Node) -> String:
	if c.get("text"): return "\"%s\"" % String(c.text).left(40)
	for l in c.find_children("*", "Label", true, false): if l.text != "" and l.visible: return "\"%s\"" % String(l.text).left(40)
	return str(c)
func _clearly(c: Node) -> bool:
	var k := 1.0
	while c is CanvasItem: k *= (c as CanvasItem).modulate.a; c = c.get_parent()
	return k > 0.5

# ---------------------------------------------------------------- the crooked serpent
## `--shot serpent_strike`, `serpent_sweep`, `serpent_breathe`, `serpent_burst`, `serpent_coil`, any act of Data.SERPENT: the crooked serpent in that act through
## the real client, seen by a pilgrim inside its ring. `serpent` alone: it circles. `--at 1.8` seconds into the act. `--hud` with its bar.
## act: [seconds into it, the camera and where it looks, in metres from the middle with x towards the base of its neck, lens]
const SERPENT_VIEWS := {
	circle = [3.0, Vector3(-30, 7, 22), Vector3(42, 9, -8), 75], wake = [4.8, Vector3(-28, 3, 14), Vector3(45, 18, 0), 75], strike = [1.7, Vector3(-4, 4, 46), Vector3(28, 8, -8), 74],
	sweep = [1.65, Vector3(-30, 8, 26), Vector3(30, 4, -4), 75], breathe = [2.2, Vector3(-6, 5, 40), Vector3(30, 5, 0), 74], burst = [1.4, Vector3(-30, 4, 30), Vector3(8, 14, -6), 74],
	swim = [2.0, Vector3(-18, 7, 28), Vector3(8, 1, -4), 75], caught = [2.0, Vector3(-16, 6, 34), Vector3(12, 6, -6), 74], coil = [8.6, Vector3(-9, 9, 6), Vector3(20, 7, -5), 90], lay = [4.0, Vector3(-18, 4, 30), Vector3(16, 7, -4), 74],
}
## Stands where the rules will: says what the serpent does, and keeps it there.
class SerpentStands extends Part:
	var told := {}
	func state() -> Dictionary: return told
static func _serpent_stage(s: Sim) -> void:
	s.ents.clear(); s.raid_t = Data.WRATH.never; s.worm_cd = 1e9; var p := SerpentStands.new(); p.id = "serpent"; p.s = s; s.parts.serpent = p
func _serpent_shot(act: String) -> void:
	if act == "": act = "circle"
	cam = w.player.cam; var p := w.player; p.camera_owned = false; p.control = false; w.hud.visible = o_hud(); var f: Feature = w.feature("serpent"); var part: SerpentStands = Net.sim.parts.serpent
	for n in w.find_children("merchants*", "Node3D", true, false): n.visible = false
	var D := Data.SERPENT; var mid: Vector2 = f.mid; var v: Array = SERPENT_VIEWS[act]; var long := float(a.get("at", str(v[0])))
	var gone := float(a.get("gone", "0.0")); var turn: float = gone / D.ring
	var g := func(q: Vector3) -> Vector3: var r := mid + Vector2(q.x, q.z).rotated(turn); return Vector3(r.x, w.terrain.height(r.x, r.y) + q.y, r.y)
	var to := mid if act in ["wake", "coil"] else mid + Vector2(14, -6).rotated(turn); var round_: float = D.acts.coil.ring if act == "coil" else D.ring
	var eye: Vector3 = g.call(v[1]); var look: Vector3 = g.call(v[2]); if a.has("eye"): var q: PackedFloat64Array = String(a.eye).split_floats(","); eye = g.call(Vector3(q[0], q[1], q[2])); if q.size() > 5: look = g.call(Vector3(q[3], q[4], q[5]))
	cam.fov = v[3]; cam.look_at_from_position(eye, look)
	var folk := [w.figs.nat.spawn(0, 1.0), w.figs.nat.spawn(1, 1.0), w.figs.nat.spawn(2, 1.0)]; var way := Vector2(look.x - eye.x, look.z - eye.z).normalized(); p.pos = w.terrain.at(Vector2(eye.x, eye.z) - way * 8.0); w.ward = 2
	var coals := []; if act in ["breathe", "coil"]: for i in 3: var c: Vector2 = mid + Vector2(6.0 + i * 11.0, 16.0 - i * 13.0).rotated(turn); coals.append([c.x - 6.0, c.y - 2.0 + i, c.x + 6.0, c.y + 3.0 - i, i + 1, 30.0])
	var told := func(what: String, sec: float) -> void: part.told = {a = [what, gone, to.x, to.y, round_, sec, 0], hp = 0.55 if act != "lay" else 0.0, open = a.has("open"), pinned = false, missing = [], coals = coals}
	told.call("circle" if act != "lay" else "lay", 0.0); f.state(part.told)
	RenderingServer.render_loop_enabled = false   # nobody sees the frames in between. Needs --fixed-fps
	for i in 30: told.call(f.act, f.since); await get_tree().process_frame
	if act != f.act: told.call(act, 0.0); f.state(part.told)
	var i := 0
	while f.since < long or i < 8:
		RenderingServer.render_loop_enabled = f.since > long - 0.25
		told.call(act, f.since)
		for j in folk.size():
			var q: Vector2 = Vector2(eye.x, eye.z) + way * (9.0 + 6.0 * j) + way.orthogonal() * [3.5, -4.0, 6.0][j]; var face := atan2(-way.x, -way.y) + PI
			w.figs.nat.put(folk[j], w.terrain.at(q), face, face, Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
		await get_tree().process_frame; i += 1
	RenderingServer.render_loop_enabled = true; told.call(act, f.since)
	if DisplayServer.get_name() != "headless":
		for k in 3: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a.out)
	print("SHOT %s at %.2f" % [a.shot, f.since]); get_tree().quit()
# ---------------------------------------------------------------- the keeps
## `--shot keep_og`, `keep_agag`, `keep_nimrod`, `keep_tubal`: a keep through the real client, at its gate, in a hall, in its court, and at the gate by night.
## `--only hall` takes just those, `field` from far off. `--flags 32` says something else of it than that it stands, see scripts/sim/parts/keep.gd. name: [camera, looks at, lens], metres from the middle of the keep.
const KEEP_VIEWS := {
	og = {gate = [Vector3(-53, 1.75, 5.5), Vector3(-30, 4.6, 0), 62], hall = [Vector3(17.4, 1.75, -10.6), Vector3(26, 2.3, 5), 76], court = [Vector3(-11.8, 1.75, 2.6), Vector3(6, 3.0, -0.4), 74], field = [Vector3(-185, 3.2, 26), Vector3(0, 7, 0), 26]},
	agag = {gate = [Vector3(-54, 1.75, 6.5), Vector3(-30, 6.2, 0), 62], hall = [Vector3(-14.6, 1.75, -17.6), Vector3(6, 2.6, -20.2), 72], court = [Vector3(-7.6, 1.75, 4.0), Vector3(12, 3.6, -0.4), 76], field = [Vector3(-185, 3.2, 26), Vector3(0, 8, 0), 26]},
	nimrod = {gate = [Vector3(-56, 1.75, 6.5), Vector3(-30, 6.0, 0), 62], hall = [Vector3(-24, 1.75, -18.6), Vector3(2, 2.8, -22.6), 74], court = [Vector3(-4.6, 1.75, 6.2), Vector3(9, 3.0, -2.0), 78], field = [Vector3(-185, 3.2, 26), Vector3(0, 8, 0), 26]},
	tubal = {gate = [Vector3(-54, 1.75, 6.5), Vector3(-28, 6.0, 0), 62], hall = [Vector3(-13.4, 1.75, -18.8), Vector3(8, 2.2, -21.6), 74], court = [Vector3(-6.6, 1.75, 4.6), Vector3(13, 4.4, -0.6), 76], field = [Vector3(-185, 3.2, 26), Vector3(0, 8, 0), 26]},
}
## Stands where the rules will: says of one keep that it stands.
class KeepStands extends Part:
	var told := {}
	func state() -> Dictionary: return told
static func _keep_stage(s: Sim, k: String, flags := 1) -> void:
	s.ents.clear(); s.raid_t = Data.WRATH.never   # no raid, and not above it: a world to which nobody ever comes has no keeps
	var camps := Strongholds.places(s.terrain); for i in range(camps.size() - 1, -1, -1): if camps[i].field >= 4: camps.remove_at(i)   # the house gave up its camp for the keep
	var held: Array = s.parts.strongholds.list; for i in range(held.size() - 1, -1, -1): if held[i].q.field >= 4: held.remove_at(i)
	if s.parts.has("keep"): return
	var p := KeepStands.new(); p.told = {k = [[Keeps.IDS.find(k), flags, 0, 0, 0, 20, 0]]}; s.add_part("keep", p)
func _keep_shots(k: String) -> void:
	cam = w.player.cam; var p := w.player; p.camera_owned = false; p.control = false; w.hud.visible = o_hud(); var f: Feature = w.feature("keep")
	RenderingServer.render_loop_enabled = false   # nobody sees the frames in between, and without a graphics card each takes seconds. Needs --fixed-fps
	for i in 40: await get_tree().process_frame
	print("SHOT %s ready" % a.shot); f.state(w.st.get("parts", {}).get("keep", {k = [[Keeps.IDS.find(k), 1, 0, 0, 0, 20, 0]]})); var v: Node3D = f.props(k); var x := v.transform
	# Nobody levels the rock for a keep that only stands in a picture: the land is put away for a flat one. --ground keeps it
	if not a.has("ground"): _keep_ground(v.position.y)
	for n in w.find_children("merchants*", "Node3D", true, false): n.visible = false   # they camp where they like while no keep stands in their way
	var only := String(a.get("only", "gate,hall,court,night")).split(","); var folk := [w.figs.nat.spawn(1, 1.0), w.figs.nat.spawn(2, 1.0)]; p.pos = v.world_at(Vector2(0, -70))
	for n: String in ["gate", "hall", "court", "field", "night"]:
		if not n in only: continue
		var q: Array = KEEP_VIEWS[k]["gate" if n == "night" else n]; Net.sim.clock = float(a.get("clock", "0.9" if n == "night" else "0.4")); w.st.clock = Net.sim.clock; w.sky.clock = Net.sim.clock
		var eye: Vector3 = x * q[0]; var to: Vector3 = x * q[1]; cam.fov = q[2]; eye.y = maxf(eye.y, w.terrain.height(eye.x, eye.z) + 2.5); cam.look_at_from_position(eye, to)
		var way := (to - eye); way.y = 0.0; way = way.normalized(); var side := way.cross(Vector3.UP)
		for i in 45:
			RenderingServer.render_loop_enabled = i >= 37
			for j in 2:   # two for the size of things
				var at := eye + way * (9.0 + 5.0 * j) + side * (-2.0 if j else 2.4); w.figs.nat.put(folk[j], Vector3(at.x, v.position.y, at.z), atan2(way.x, way.z), atan2(way.x, way.z), Figures.IDLE, 0.0, 0.0, 1, 1.0, 0.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(a.out).trim_suffix(".png") + "_%s.png" % n)
		RenderingServer.render_loop_enabled = false
		print("SHOT %s %s, %d draws, %d objects" % [a.shot, n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	RenderingServer.render_loop_enabled = true; await get_tree().process_frame
	get_tree().quit()
func _keep_ground(y: float) -> void:
	w.tv.visible = false; w.garden.visible = false
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); g.mesh = pm; var m: ShaderMaterial = Mats.slot("stem").duplicate(); for c in ["tint", "tint2", "through"]: m.set_shader_parameter(c, Color("4aa866"))
	m.set_shader_parameter("rough", 1.0); g.material_override = m; g.position.y = y - 0.01; w.add_child(g)
## `--shot camp`: held ground, a picture each for day, night, from the field, inside and after it has fallen. `--shot spoils`: the five in the grass.
## `--only near,night` takes just those.
func _camp() -> void:
	done = true; var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; cam = p.cam; var f: Feature = w.feature("strongholds"); var part = s.parts.strongholds; var out := String(a.out).trim_suffix(".png"); var only := String(a.get("only", "")).split(",", false)
	s.raid_t = 0.0; part._look(); f.state(part.state()); var held: Array = Strongholds.places(w.terrain)
	var snap := func(n: String, clock: float, eye: Vector3, to: Vector3) -> void:
		s.clock = clock; w.st.clock = clock; w.sky.clock = clock; w.sky._last = -1.0; w.tv.update(eye, 0.0); w.garden.update(eye, 0.0, true); cam.fov = 62.0
		for i in 16: cam.look_at_from_position(eye, to); RenderingServer.render_loop_enabled = i >= 13; await get_tree().process_frame   # drawn only at the end: without a card a picture takes seconds
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT camp ", n)
	var ground := func(q: Vector2, up: float) -> Vector3: return w.terrain.at(q) + Vector3.UP * up
	w.hud.visible = false
	if a.shot == "spoils":
		var at: Vector2 = held[0].at + Vector2(0, 9); p.pos = w.terrain.at(at + Vector2(0, 40))
		var row := {at = [], spoils = PackedInt32Array()}; for i in 5: var q := at + Vector2((i - 2) * 1.1, 0); row.spoils.append_array([i + 1, i, roundi(q.x * 10.0), roundi(q.y * 10.0)])
		var keep: Dictionary = part.state(); keep.spoils = row.spoils
		for i in 5: var q := at + Vector2((i - 2) * 1.1, 0); part.spoils[i + 1] = [i, q, 300.0]
		f.state(keep); await snap.call("day", 0.40, ground.call(at + Vector2(0.3, 3.6), 1.7), ground.call(at, 0.1)); await snap.call("night", 0.93, ground.call(at + Vector2(0.3, 3.6), 1.7), ground.call(at, 0.1))
		get_tree().quit(); return
	var views := []   ## [name, id of the place, clock]
	for n in ["near", "night", "field", "inside", "fallen"]: views.append([n, 2, 0.93 if n == "night" else 0.40])
	for h in [4, 5, 6]: views.append(["house%d" % held[h].house, h, 0.40])
	for v: Array in views:
		if only and not v[0] in only: continue
		var q: Dictionary = held[v[1]]; var c: Vector2 = q.at; var way: Vector2 = ((Data.erg_center(q.field) if q.kind else Vector2.ZERO) - c).normalized(); var side := way.orthogonal()
		var eye: Vector3 = ground.call(c + way * 11.0 + side * 5.0, 3.0); var to: Vector3 = ground.call(c + way * 1.0, 1.6)
		if v[0] == "field": eye = ground.call(c + way * 55.0 + side * 8.0, 4.0); to = ground.call(c, 3.0)
		if v[0] == "inside": eye = ground.call(c + way * 6.5 - side * 2.0, 2.4); to = ground.call(c - way * 3.0 + side * 1.0, 0.9)
		p.pos = w.terrain.at(c + way * 30.0); s.players[w.my_id].pos = p.pos; s.players[w.my_id].stamp = s.time
		if v[0] == "fallen":
			await snap.call("standing", v[2], eye, to)
			for h in part.list: if h.q.id == v[1]: part._sleep(h); h.broken = true; h.ever = true; part.fence(h)
			f.state(part.state()); f.fell(v[1]); for i in 12: cam.look_at_from_position(eye, to); await get_tree().process_frame   # 30 a second: it comes down in 1.6
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_falling.png")
			RenderingServer.render_loop_enabled = false; for i in 75: await get_tree().process_frame
		await snap.call(v[0], v[2], eye, to)
	if not only or "map" in only:
		w.hud.visible = true; s.players[w.my_id].pos = w.terrain.at(Vector2(40, 40)); p.pos = s.players[w.my_id].pos; for h in part.list: f._seen[h.q.id] = true
		w.hud.open("map"); for i in 30: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_map.png")
	get_tree().quit()
## `--shot fort_gihon`, `fort_pison`, `fort_euphrates`: the fortress from the ground before its gate, guards there. `fort_yard`: inside. `fort_fall`: half way down.
## `manna_works`: the works of a field, of the first one, or --field N. --clock 0.92 for the night, --view far or above for another look at the fortress.
## name: [field, camera, looks at, angle, [[guard at, yaw in degrees], ...]], in the fortress's frame
const FORTS := {
	fort_gihon = [1, Vector3(-5.5, 1.75, -55), Vector3(0.3, 7.6, -30), 62.0, [[Vector2(-2.6, -33), 0.0], [Vector2(2.9, -32.6), 0.0]]],
	fort_pison = [2, Vector3(-9, 1.75, -55), Vector3(0.5, 6.6, -30), 62.0, [[Vector2(-3, -33), 0.0], [Vector2(3.2, -32.6), 0.0]]],
	fort_euphrates = [3, Vector3(-8, 1.75, -54), Vector3(0.5, 7.0, -28), 62.0, [[Vector2(-2.9, -32), 0.0], [Vector2(2.4, -31.5), 0.0]]],
	fort_yard = [1, Vector3(5.6, 1.75, 8.0), Vector3(-2, 7, -8), 80.0, [[Vector2(-3.6, -3), 160.0], [Vector2(2.5, -6), 190.0]]],
	fort_fall = [2, Vector3(30, 19.0, -56), Vector3(0, 2.0, -8), 62.0, []],
	manna_works = [1, Vector3(-8, 4.0, -19), Vector3(0, 2.0, 0), 60.0, []]}
func _forts() -> void:
	done = true; var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; cam = p.cam; w.hud.visible = false; var q: Array = FORTS[a.shot]; var field := int(a.get("field", str(q[0]))); var out := String(a.out).trim_suffix(".png")
	s.parts.dev.still = true; s.raid_t = 0.0; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; var part: Strongholds = s.parts.strongholds; part._look(); w.feature("strongholds").state(part.state()); s.parts.diggings.second(); w.feature("diggings").state(s.parts.diggings.state())
	var c: Vector2 = w.terrain.outposts[field]; var way := Data.erg_center(field) - c; var yaw := 0.0
	if a.shot == "manna_works": var d: Dictionary = Diggings.places(w.terrain).filter(func(x): return x.field == field)[0]; c = d.at; yaw = d.yaw
	else: yaw = atan2(-way.x, -way.y)
	var at := func(v: Vector3) -> Vector3: var o := c + Vector2(v.x, v.z).rotated(-yaw); return Vector3(o.x, w.terrain.height(c.x, c.y) + v.y, o.y)
	var eye: Vector3 = at.call(q[1]); var to: Vector3 = at.call(q[2]); var fov: float = q[3]
	if a.get("view", "") == "far": eye = at.call(Vector3(-20, 4, -150)); to = at.call(Vector3(0, 8, 0)); fov = 30.0
	if a.get("view", "") == "above": eye = at.call(Vector3(-34, 60, -58)); to = at.call(Vector3(0, 0, 1)); fov = 55.0
	if a.shot == "manna_works": eye.y = maxf(eye.y, w.terrain.height(eye.x, eye.z) + 3.0)
	p.pos = w.terrain.at(c + (Vector2(eye.x, eye.z) - c).normalized() * minf(70.0, Vector2(eye.x, eye.z).distance_to(c))); s.players[w.my_id].pos = p.pos; s.players[w.my_id].stamp = s.time
	for g: Array in q[4]:
		var e := s.spawn("enemy", c + (g[0] as Vector2).rotated(-yaw), "raider"); e.house = field % Data.HOUSES.size(); e.maxhp = 99999.0; e.hp = 99999.0; e.yaw = yaw + deg_to_rad(g[1]); e.post = e.pos; e.leash = Strongholds.STILL; e.state = "idle"
	var clock := float(a.get("clock", "0.40")); var see := func(count: int, drawn: int) -> void:
		for i in count:
			s.clock = clock; w.st.clock = clock; w.sky.clock = clock; w.sky._last = -1.0; s.players[w.my_id].stamp = s.time; cam.fov = fov; cam.look_at_from_position(eye, to); RenderingServer.render_loop_enabled = i >= count - drawn; await get_tree().process_frame   # drawn only at the end: without a card a picture takes seconds
	w.tv.update(eye, 0.0); w.garden.update(eye, 0.0, true); await see.call(24, 6)
	if a.shot == "fort_fall":
		for h in part.list: if h.q.kind == Strongholds.HOLD and h.q.field == field: part._sleep(h); h.broken = true; h.ever = true; part.fence(h)
		w.feature("strongholds").state(part.state()); w.feature("forts").state({}); await see.call(int(a.get("frames", "86")), 20)
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + ".png"); print("SHOT %s draws %d, primitives %d" % [a.shot, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	if a.has("cost"): await _cost(see, field)
	get_tree().quit()
## --cost: what the fortress adds to the picture, drawn and hidden: draw calls, triangles and the milliseconds of the card.
func _cost(see: Callable, field: int) -> void:
	var f: Feature = w.feature("forts"); var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	for shown: int in [1, 0]:
		for n: GeometryInstance3D in f.forts[field].near + f.forts[field].far: n.layers = shown
		var ms := 1e9; for i in 4: await see.call(1, 1); await RenderingServer.frame_post_draw; if i > 1: ms = minf(ms, RenderingServer.viewport_get_measured_render_time_gpu(vp) + RenderingServer.viewport_get_measured_render_time_cpu(vp))
		print("SHOT cost %s: draws %d, primitives %d, %.0f ms" % ["with" if shown else "without", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), ms])
## `--shot friends`: two in the ring from outside and through the eyes, and the watchmen behind somebody who walks into a camp.
func _ringside() -> void:
	done = true; var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; cam = p.cam; var out := String(a.out).trim_suffix(".png")
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; Settings.v.blades = true; w.hud.visible = false; s.clock = 0.4
	var c := Vector2(30, 60); var q: Sim.P = s.join(2, "Boaz"); q.guise = Look.any(5); w.looks[2] = q.guise; var me: Sim.P = s.players[w.my_id]
	var stand := func(spot: Vector2, to: Vector2) -> void: p.pos = w.terrain.at(spot); p.yaw = atan2(-(to.x - spot.x), -(to.y - spot.y)); p.body_yaw = p.yaw; p.weapon = 1; me.pos = p.pos; me.yaw = p.yaw; me.arm = Arms.byte("sword", 1)
	var friend := func(spot: Vector2, to: Vector2, anim: int) -> void: q.pos = w.terrain.at(spot); q.yaw = atan2(-(to.x - spot.x), -(to.y - spot.y)); q.look = q.yaw; q.anim = anim; q.arm = Arms.byte("sword", 1); q.block = anim == Figures.BLOCK; q.stamp = s.time
	var only := String(a.get("only", "")).split(",", false); for i in 60: await get_tree().process_frame   # or `--only offer` alone is taken while the windows are still rehearsing
	var shoot := func(n: String, eye: Vector3, to: Vector3, count: int) -> void:
		if only and not n in only: return
		while not w.figs.dressed(): await get_tree().process_frame   # what they wear is still being read: limbs without bodies
		w.sky.clock = 0.4; w.st.clock = 0.4; w.sky._last = -1.0; if eye.is_finite(): w.tv.update(eye, 0.0); w.garden.update(eye, 0.0, true)
		for i in count: q.stamp = s.time; me.pos = p.pos; if eye.is_finite(): cam.fov = 62.0; cam.look_at_from_position(eye, to); RenderingServer.render_loop_enabled = i >= count - 3; await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT friends ", n)
	var duel: Duel = s.parts.duel; duel._in = {w.my_id: true, 2: true}
	stand.call(c + Vector2(0, 1.4), c); friend.call(c + Vector2(0, -1.4), c, Figures.BLOCK); duel.duels = [{a = w.my_id, b = 2, c = c, hp = [72.0, 48.0], won = [1, 0], of = 3, phase = "fight", t = 0.0, lost = -1}]; w.feature("duel").state(duel.state())
	var at := func(v: Vector2, up: float) -> Vector3: return w.terrain.at(v) + Vector3.UP * up
	p.view.first_person = false; await shoot.call("ring", at.call(c + Vector2(8.5, 3.0), 4.2), at.call(c, 0.8), 30)
	p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pitch = -0.12; w.hud.visible = true; await shoot.call("eyes", Vector3.INF, Vector3.ZERO, 24)
	# asked, and then the one who has to yield
	duel.duels = []; w.feature("duel").state({o = {w.my_id: [2, 5.0]}}); await shoot.call("offer", Vector3.INF, Vector3.ZERO, 12)
	duel.duels = [{a = w.my_id, b = 2, c = c, hp = [0.0, 31.0], won = [0, 2], of = 3, phase = "kneel", t = 3.0, lost = w.my_id}]; w.feature("duel").state(duel.state()); p.view.first_person = false; p.control = false; p.camera_owned = false; friend.call(c + Vector2(0, -0.6), c + Vector2(0, 1.4), Figures.LIGHT); await shoot.call("yield", at.call(c + Vector2(3.6, 2.2), 1.9), at.call(c + Vector2(0, 0.6), 0.9), 30)
	# the watchmen: a tower, its three, and the camp on the rock beside the second field
	p.control = false; p.camera_owned = false; p.view.first_person = false; w.hud.visible = false; duel.duels = []; w.feature("duel").state({}); s.leave(2)
	var part: Strongholds = s.parts.strongholds; s.raid_t = 0.0; part._look(); w.feature("strongholds").state(part.state()); var held: Array = Strongholds.places(w.terrain); var camp: Vector2 = held[4].at
	var way := (Data.erg_center(held[4].field) - camp).normalized(); var here := camp + way * 24.0; stand.call(here, camp)
	var b := s.fac.add("barracks", Factory.tile(w.terrain.at(here + way * 14.0)), 0); s.parts.watchmen.with = {me.name: b.id}
	for i in 3: var g := s.spawn("guard", here + way * 3.0 + way.orthogonal() * (i - 1) * 2.2); g.home = b.id; g.maxhp = 200.0; g.hp = 200.0
	await shoot.call("watchmen", at.call(here + way * 9.0 + way.orthogonal() * 5.0, 5.0), at.call(camp + way * 8.0, 1.0), 45)
	await _marks(shoot)
	get_tree().quit()
## `--shot servants`: a potter's house at work, a servant from close by with something in its hands, one that cracks, and both windows. `--only yard,near` picks some.
func _clay() -> void:
	done = true; var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; cam = p.cam; var out := String(a.out).trim_suffix(".png"); w.hud.visible = false
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; s.clock = 0.4; for k in Data.ITEMS: s.storage[k] = 900
	var o := Factory.tile(w.terrain.at(Vector2(30, 66))); var made := func(type: String, tile: Vector2i, rot: int) -> Factory.B: var b := s.fac.add(type, o + tile, rot); s.emit.call("badd", [b.id, b.type, b.pos, b.rot, b.hp, "", ""], 0); return b
	var home: Factory.B = made.call("potter", Vector2i.ZERO, 1); var full: Factory.B = made.call("crate", Vector2i(-5, 4), 1); var store: Factory.B = made.call("silo", Vector2i(6, 1), 1); var kept: Factory.B = made.call("crate", Vector2i(-6, -1), 1); made.call("turret", Vector2i(4, 7), 1)
	s.fac.nat.put_inv(home.id, Data.IDX.water, 16); s.fac.nat.give(full.id, Data.IDX.gear, 200); s.fac.nat.give(full.id, Data.IDX.plate, 200); var S: Servants = s.parts.servants
	for i in 4: S._wake(home)
	S._mark(full.id, ["", 0]); S._mark(kept.id, ["gear", 120]); var me: Sim.P = s.players[w.my_id]; var c := home.center(); var l: Array = S.house(home).all
	p.pos = w.terrain.at(c + Vector2(-7, 11)); me.pos = p.pos; p.view.first_person = true
	RenderingServer.render_loop_enabled = false; for i in 420: me.pos = p.pos; await get_tree().process_frame
	printerr("SHOT servants begins")
	var at := func(v: Vector2, up: float) -> Vector3: return w.terrain.at(v) + Vector3.UP * up
	var shoot := func(n: String, viewer: Callable, count: int) -> void:
		if a.has("only") and not n in String(a.only).split(","): return
		for i in count:
			s.clock = 0.4; w.sky.clock = 0.4; w.st.clock = 0.4; me.pos = p.pos; var q: Array = viewer.call(); cam.fov = 50.0; cam.look_at_from_position(q[0], q[1]); w.tv.update(q[0], 0.0); w.garden.update(q[0], 0.0, i == 0)
			RenderingServer.render_loop_enabled = i >= count - 3; await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT servants ", n)
	await shoot.call("yard", func(): return [at.call(c + Vector2(-9, 14), 5.0), at.call(c + Vector2(0, 2), 1.2)], 30)
	var f: Feature = w.feature("servants"); var close := func(which: Callable) -> Array:
		var r: PackedFloat32Array = f.view.seen(); var i := 0
		for k in range(0, r.size(), 8): if which.call(k, r): i = k; break
		if r.is_empty(): return [at.call(c, 5.0), at.call(c + Vector2.ONE, 0.0)]
		var q := Vector3(r[i + 1], r[i + 2], r[i + 3]); var eye_ := Vector3.ZERO
		for turn: float in [0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6]:   # from the first side on which nothing stands
			eye_ = Vector3(-sin(r[i + 4] + turn), 0.0, -cos(r[i + 4] + turn)); if range(1, 10).all(func(m: int) -> bool: return s.fac.at(Factory.tile(q + eye_ * m * 0.4)) == null): break
		return [q + eye_ * 2.6 + Vector3.UP * 1.35, q + Vector3.UP * 0.68]
	for i in 600:   # until one has something in its hands, on the way
		if l.any(func(v): return v.n > 0 and v.state == Servants.WALK and v.at.distance_to(full.center()) > 5.0 and v.at.distance_to(store.center()) > 5.0): break
		me.pos = p.pos; await get_tree().process_frame
	await shoot.call("near", close.bind(func(k: int, r: PackedFloat32Array) -> bool: return r[k + 6] > 0.9), 24)
	S.house(home).bits = 0; for v: Servants.One in l: v.legs = []; v.n = 0; v.item = ""; v.wait = 1e9; v.wet = 0.0; v.crack = 0.8
	s.parts.land.fix(0.0); s.fac.nat.fetch(home.id, Data.IDX.water, 99); await shoot.call("cracked", close.bind(func(_k: int, _r: PackedFloat32Array) -> bool: return true), 40)
	S.house(home).bits = Servants.ALL; s.parts.land.fix(1.0); s.fac.nat.put_inv(home.id, Data.IDX.water, 14); w.hud.visible = true; await get_tree().create_timer(1.2).timeout; var eye := func() -> Array: return [at.call(c + Vector2(-3, 10), 1.7), at.call(c, 1.6)]
	f.b = w.fac.all[home.id]; w.hud.open("servants"); await shoot.call("house", eye, 40); w.hud.close(); f.b = w.fac.all[kept.id]; w.hud.open("servants"); await shoot.call("chest", eye, 40)
	get_tree().quit()
## `--shot banner`: you bear the banner of a broken house, a friend beside you wears the sash of another. From before and behind, lying, and through your own eyes.
func _standard() -> void:
	done = true; var p := w.player; var s := Net.sim; p.control = false; p.camera_owned = false; cam = p.cam; var out := String(a.out).trim_suffix(".png")
	s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.worm_cd = 1e9; Settings.v.blades = true; w.hud.visible = false; s.clock = 0.4
	var c := Vector2(30, 60); var q: Sim.P = s.join(2, "Boaz"); q.guise = Look.any(5); w.looks[2] = q.guise; var me: Sim.P = s.players[w.my_id]
	var stand := func(spot: Vector2, to: Vector2) -> void: p.pos = w.terrain.at(spot); p.yaw = atan2(-(to.x - spot.x), -(to.y - spot.y)); p.body_yaw = p.yaw; p.weapon = 1; me.pos = p.pos; me.yaw = p.yaw; me.arm = Arms.byte("sword", 1)
	var friend := func(spot: Vector2, to: Vector2) -> void: q.pos = w.terrain.at(spot); q.yaw = atan2(-(to.x - spot.x), -(to.y - spot.y)); q.look = q.yaw; q.arm = Arms.byte("sword", 1); q.stamp = s.time
	RenderingServer.render_loop_enabled = false; for i in 60: await get_tree().process_frame
	printerr("SHOT banner begins")
	var shoot := func(n: String, eye: Vector3, to: Vector3, count: int) -> void:
		if a.has("only") and not n in String(a.only).split(","): return
		while not w.figs.dressed(): await get_tree().process_frame
		w.sky.clock = 0.4; w.st.clock = 0.4; w.sky._last = -1.0; if eye.is_finite(): w.tv.update(eye, 0.0); w.garden.update(eye, 0.0, true)
		for i in count: q.stamp = s.time; me.pos = p.pos; if eye.is_finite(): cam.fov = 48.0; cam.look_at_from_position(eye, to); RenderingServer.render_loop_enabled = i >= count - 3; await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + "_" + n + ".png"); print("SHOT banner ", n)
	var part: Bearer = s.parts.bearer; s.parts.duel._in = {w.my_id: true, 2: true}; part.house = 2; part.who = w.my_id; part.time_left = 252.0; part.sash = {"Boaz": [1, s.day() + 3]}; w.feature("bearer").state(part.state())
	var at := func(v: Vector2, up: float) -> Vector3: return w.terrain.at(v) + Vector3.UP * up
	stand.call(c + Vector2(-0.8, 0), c + Vector2(-0.8, 5)); friend.call(c + Vector2(0.8, 0), c + Vector2(0.8, 5)); p.view.first_person = false
	await shoot.call("front", at.call(c + Vector2(1.2, 4.6), 1.9), at.call(c, 1.35), 30)
	await shoot.call("back", at.call(c + Vector2(-3.0, -3.8), 2.3), at.call(c, 1.4), 12)
	await shoot.call("sash", at.call(c + Vector2(1.5, 1.8), 1.6), at.call(c + Vector2(0.8, 0), 1.25), 12)
	p.control = true; p.camera_owned = true; p.view.first_person = true; p.view.own_blend = 1.0; p.pitch = -0.08; w.hud.visible = true; stand.call(c + Vector2(0, -2.6), c); friend.call(c, c + Vector2(0, -5)); await shoot.call("eyes", Vector3.INF, Vector3.ZERO, 24)
	p.control = false; p.camera_owned = false; p.view.first_person = false; w.hud.visible = false; part.who = 0; part.at = c + Vector2(0, 1.5); part.lie = 60.0; w.feature("bearer").state(part.state())
	stand.call(c + Vector2(-1.6, 1.5), c + Vector2(0, 1.5)); friend.call(c + Vector2(1.6, 1.5), c + Vector2(0, 1.5))
	await shoot.call("lying", at.call(c + Vector2(0.8, 7.5), 2.4), at.call(c + Vector2(0, 1.5), 1.6), 20)
	get_tree().quit()
## The marks of supplied defence: a watching eye, a great bow and a watchmen's tower, each full, low and empty.
func _marks(shoot: Callable) -> void:
	var s := Net.sim; var sup := PackedInt32Array(); var c := Factory.tile(w.terrain.at(Vector2(-60, 120))); s.ents.clear()
	for row in 3:
		for col in 3: var b := s.fac.add(["turret", "harpoon", "barracks"][col], c + Vector2i(col * 7, row * 7), 0); sup.append_array([b.id, 2 - row])
	var mid := Vector2(c + Vector2i(8, 8)) * Data.TILE; var f := w.feature("writings"); var hold := func() -> void: f.state({study = f.study, sup = sup})
	get_tree().process_frame.connect(hold)
	await shoot.call("marks", w.terrain.at(mid + Vector2(3, 27)) + Vector3.UP * 13.0, w.terrain.at(mid) + Vector3.UP * 3.0, 24)
	await shoot.call("marks_near", w.terrain.at(mid + Vector2(-2, 16)) + Vector3.UP * 7.0, w.terrain.at(mid + Vector2(0, 5)) + Vector3.UP * 4.0, 8)
	get_tree().process_frame.disconnect(hold)
