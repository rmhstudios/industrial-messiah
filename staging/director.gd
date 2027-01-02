class_name Director
extends Node
## Camera control for screenshots and the trailer. `--shot NAME --out FILE` renders one staged picture and quits.
## Here is what every picture needs, the still pictures that are only a place to stand and to look from, and what the finished game needs: `fight`, of which
## tools/ci/fresh.sh takes a picture from an export, and `bench`, the console's `benchmark`. All other scenes lie in staging/scenes, which no export takes along.
## A new scene is a function there and a row in its `serves`, see staging/scene.gd.

const SCENES := "res://staging/scenes"
## The names that are pictures of this file, besides those in SHOTS. `ready` is tools/ready.sh, which needs the situation and no picture.
const OWN := [
	"bench",
	"callings",
	"home",
	"inside",
	"ready",
	"shack",
	"tent",
	"tow",
	"wreck",
]
static var _served := {}   ## name -> what its scene file says of it, and the file
var w: World; var a := {}; var t := 0.0; var frames := 0; var cam: Camera3D
var _entry := {}   ## of the picture that is being taken
var _scene: Node
var _scenes := {}
const SHOTS := {
	ice = [0.36, Vector3.ZERO, Vector3.ZERO, 55], follow = [0.36, Vector3.ZERO, Vector3.ZERO, 55], follow_far = [0.36, Vector3.ZERO, Vector3.ZERO, 55], vesper = [0.77, Vector3.ZERO, Vector3.ZERO, 55], baskets = [0.40, Vector3.ZERO, Vector3.ZERO, 55], wave = [0.36, Vector3.ZERO, Vector3.ZERO, 55], idle = [0.36, Vector3.ZERO, Vector3.ZERO, 55],
	frogs = [0.36, Vector3(8.8, 1.7, 42.4), Vector3(4.0, 0.3, 33.5), 55], locusts = [0.36, Vector3(-28, 2.4, 71), Vector3(-43, 3.4, 54), 60], darkness = [0.36, Vector3(-3, 1.75, 40), Vector3(-3, 1.3, 25), 65], blood = [0.36, Vector3.ZERO, Vector3.ZERO, 60], lampstand = [0.36, Vector3(-0.6, 1.5, 28.6), Vector3(-3, 1.0, 25), 45],
	dive = [0.36, Vector3.ZERO, Vector3.ZERO, 55],
	reach = [0.36, Vector3.ZERO, Vector3.ZERO, 55],
	flows = [0.36, Vector3.ZERO, Vector3.ZERO, 55], readout = [0.36, Vector3.ZERO, Vector3.ZERO, 55], swift = [0.36, Vector3(16, 12, 40), Vector3(24, 0, 8), 55], cords = [0.36, Vector3(16, 12, 40), Vector3(24, 0, 8), 55], chariots = [0.36, Vector3(16, 12, 40), Vector3(24, 0, 8), 55], hub = [0.36, Vector3(34, 13, 40), Vector3(-6, 5, -4), 60], factory = [0.33, Vector3(-62, 12, 2), Vector3(-34, 2, -34), 55], dressed = [0.33, Vector3(-62, 12, 2), Vector3(-34, 2, -34), 55], subdued = [0.33, Vector3(-62, 12, 2), Vector3(-34, 2, -34), 55], tablet = [0.33, Vector3(-60, 13, 10), Vector3(-41, 1, -21), 55], sand = [0.33, Vector3(60, 0, 235), Vector3(-40, 2, 300), 55], harvester = [0.68, Vector3(16, 0, 250), Vector3(-4, 3, 232), 42], figure = [0.70, Vector3(1.5, 0, 0), Vector3(0, 1.2, 0), 40],
	prints = [0.66, Vector3(30, 0, 240), Vector3(8, 0, 268), 60], worm = [0.70, Vector3(62, 0, 268), Vector3(0, 10, 235), 50], worm2 = [0.66, Vector3(14, 0, 186), Vector3(0, 13, 232), 58], dusk = [0.735, Vector3(90, 0, 60), Vector3(-10, 6, 0), 55], night = [0.93, Vector3(-50, 10, 30), Vector3(0, 6, -10), 60], leviathan = [0.33, Vector3.ZERO, Vector3.ZERO, 46], leviathan_side = [0.68, Vector3.ZERO, Vector3.ZERO, 50], leviathan_night = [0.80, Vector3.ZERO, Vector3.ZERO, 50], leviathan_up = [0.70, Vector3.ZERO, Vector3.ZERO, 52], leviathan_worm = [0.70, Vector3.ZERO, Vector3.ZERO, 55], behemoth = [0.33, Vector3.ZERO, Vector3.ZERO, 46], behemoth_side = [0.40, Vector3.ZERO, Vector3.ZERO, 50], behemoth_back = [0.36, Vector3.ZERO, Vector3.ZERO, 50], behemoth_up = [0.70, Vector3.ZERO, Vector3.ZERO, 52], thopter = [0.64, Vector3(20, 0, 16), Vector3(0, 0, 0), 50], fight = [0.70, Vector3(0, 0, 0), Vector3(0, 0, 0), 48], vista = [0.30, Vector3(250, 46, 330), Vector3(-200, -10, -200), 60]}

## What the scene files serve. An export does not take them along, so there it is nothing.
static func served() -> Dictionary:
	if not _served.is_empty():
		return _served
	for file in ResourceLoader.list_directory(SCENES):
		if not file.ends_with(".gd"):
			continue
		var script: Variant = load(SCENES.path_join(file))
		var said: Dictionary = script.serves()
		for picture: String in said:
			assert(not _served.has(picture), "two scene files serve " + picture)
			_served[picture] = said[picture].merged({file = file.get_basename(), script = script})
	return _served

static func entry(shot: String) -> Dictionary:
	var all := served()
	if all.has(shot):
		return all[shot]
	for key: String in all:
		if key.ends_with("*") and shot.begins_with(key.trim_suffix("*")):
			return all[key]
	return {}

## Every name there is a picture for.
static func names() -> Array:
	var all := {}
	for shot: String in OWN + SHOTS.keys() + served().keys():
		all[shot] = true
	var sorted := all.keys()
	sorted.sort()
	return sorted

## The scene file of that name, made once and under this node.
func scene(file: String) -> Node:
	if not _scenes.has(file):
		var made: Node = load(SCENES.path_join(file + ".gd")).new()
		made.director = self
		add_child(made)
		_scenes[file] = made
	return _scenes[file]

static func _hook(e: Dictionary, hook: String, s: Sim, o: Dictionary) -> void:
	if e.has(hook):
		e.script.call(e[hook], s, o)

## Builds the situation of a picture before there is a world. False if there is no picture of that name.
static func prepare(o: Dictionary) -> bool:
	var n: String = o.shot
	var said := entry(n)
	if said.is_empty() and not SHOTS.has(n) and not OWN.has(n):
		printerr("SHOT %s: there is no such picture. There are: %s" % [n, " ".join(names())])
		return false
	var s := Net.sim
	Stage.rich(s, 9, said.get("hub", not n in ["shack", "home", "inside"]))
	_hook(said, "early", s, o)
	if o.has("taken"): s.spice.nat.extracted = s.spice.reserve * float(o.taken); s.finished = float(o.taken) > 1.0; s.objective = Data.OBJECTIVES.size(); while s.level + 1 < Data.PROPHECIES.size() and Data.PROPHECIES[s.level + 1].pct <= float(o.taken): s.level += 1   # --hud --taken 1.12 shows the counter after the last rank, 1.0 --frames 120 the screen that marks it
	if n in ["shack", "home", "inside"]: Stage.home(s, 0 if n == "shack" else 5)
	if n in ["works", "stream"] or o.get("what", "") in ["works", "stroll"]: Stage.works(s); for k in s.storage: s.storage[k] = 9e5
	if n in ["seasons", "hub", "tower", "factory", "tablet", "plan", "carve", "aloft", "dusk", "night", "vista", "bench", "frames", "ui", "dressed", "subdued", "plagues", "wonders", "parley", "prayer"] or o.get("what", "") in ["hub", "low", "dusk", "night", "graze"]: Stage.base(s)
	if n in ["dressed", "subdued"]: Stage.tended(s, n == "dressed")
	if n in ["harvester", "vista", "bench"]: Stage.harvesters(s, 5)
	if n in ["frogs", "locusts", "darkness", "blood", "lampstand"]: Stage.plague(s, n if n != "lampstand" else "")
	if n == "tent": s.fac.add("tent", _tent_spot(s), 1)
	if n == "callings": Stage.callings(s)
	var big: String = n.get_slice("_", 0); if Data.GIANTS.has(big): var e := s.spawn("harvester", _flat(s), big); e.maxhp = 9e9; e.hp = 9e9; e.driver = 99; e.dig = not n.ends_with("_up"); e.quiet = 1e9; e.yaw = 0.5
	if n == "leviathan_worm": var e := s.serpents.spawn_worm(_flat(s), false, false, "old"); e.pos = _flat(s) + Vector2(38, 22); e.yaw = 0.9; e.state = "emerge"; e.dist = -1.0; e.t = 0.0
	if Data.GIANTS.has(big) and n.ends_with("_up"): for e in s.crawlers.giants(): e.lift = 0.72; e.span = 1e6; e.from = e.pos; e.to = e.pos + Vector2(0.1, 0.1)
	if n.begins_with("worm"): var e := s.serpents.spawn_worm(Data.erg_center(0)); e.pos = Data.erg_center(0); e.yaw = 0.15; e.state = "emerge"; e.dist = -1.0; e.t = 0.0
	if n in ["wreck", "tow"]:
		s.tick(1.05); var at: Vector2 = s.terrain.wrecks[0]; var h := s.spawn("harvester", at + at.normalized() * -14.5); h.maxhp = 600; h.hp = 600; h.yaw = atan2(at.x, at.y); h.state = "idle"
		for e: Sim.Ent in s.ents.values(): if n == "tow" and e.kind == "wreck" and e.home == 0: e.hopper = h.id; e.yaw = h.yaw
		if n == "wreck": s.ents.erase(h.id)
	if n in ["flows", "ui"]: Stage.flows(s, Vector2i((_flat(s) / Data.TILE).floor()))
	if n in ["chariots", "ui"]: Stage.chariots(s)
	_hook(said, "staged", s, o)
	if o.has("fire"): s.gear["*"] = ["blade2", "blade3"]
	if n == "thopter": var e := s.spawn("thopter", Vector2(180, 80)); e.driver = 99
	if n in ["fight", "bench", "frames"]: for i in 9: var e := s.spawn("enemy", Vector2(70 + (i % 3) * 3.0, 40 + i * 1.6), ["raider", "duelist", "champion"][i % 3]); e.house = i % 4; e.maxhp = 99999; e.hp = 99999
	s.parts.fruit.plant()
	_hook(said, "planted", s, o)
	var clock: float = said.get("clock", SHOTS.get(n, SHOTS.hub)[0])
	s.clock = float(o.get("clock", clock))
	_hook(said, "timed", s, o)
	s.parts.land.settle()   # as if all that had stood here for a long time
	_hook(said, "settled", s, o)
	if o.has("herd"): for i in 8: s.parts.beasts.bring(Beasts.KINDS[i], Vector2(80, 0).rotated(i * TAU / 8.0), 4 if i % 2 else 3)
	return true

func start() -> void:
	_entry = entry(a.shot)
	if not _entry.is_empty():
		_scene = scene(_entry.file)
	if _entry.has("play"):
		_scene.call(_entry.play)
		return
	cam = w.player.cam; w.player.camera_owned = false; w.player.control = false; w.hud.visible = o_hud(); var p := w.player
	match a.shot:
		"shack": p.pos = w.terrain.at(Vector2(1.5, 7.5)); p.body_yaw = 0.3
		"tent": var at: Vector2 = w.fac.of("tent")[0].center(); p.pos = w.terrain.at(at + Vector2(-2.6, 2.4)); p.body_yaw = -2.4
		"home": p.pos = w.terrain.at(Vector2(3, 15)); p.body_yaw = -0.5
		"inside": p.pos = w.terrain.at(Vector2(9, 5)); p.pos.y = w.fac.deck(Vector3(9, p.pos.y + 1.0, 5)); p.body_yaw = 2.2
		"callings": p.pos = w.terrain.at(Vector2(3, 15)); p.body_yaw = -0.5; w.hud.visible = true; w.hud.open("callings")
		"figure": p.pos = w.terrain.at(Vector2(0, 160)); p.body_yaw = 0.6; p.weapon = 1; p.anim = 1 << 5
		"wreck", "tow": var at: Vector2 = w.terrain.wrecks[0]; var side := at.normalized().rotated(PI * 0.5); p.pos = w.terrain.at(at + side * 7.0); p.body_yaw = atan2(side.x, side.y)
		"fight": p.pos = w.terrain.at(Vector2(68, 48)); p.body_yaw = -1.6; p.weapon = 1; p.pose = int(a.get("act", str(Figures.BLOCK))) | 32; p.anim = p.pose
		"sand", "worm", "worm2": p.pos = w.terrain.at(Vector2(10, 262)); p.weapon = 1
		"frogs", "locusts", "darkness", "blood": w.feature("plagues").view.settle(); var at: Array = String(a.get("stand", {locusts = "-34,63,0.9", darkness = "-1.6,31,2.9", blood = "0,9,0"}.get(a.shot, "5.4,37.5,0.4"))).split_floats(","); p.pos = w.terrain.at(Vector2(at[0], at[1])); p.body_yaw = at[2]   # --stand x,z,yaw
	if _entry.has("still"):
		_scene.call(_entry.still)
	if a.has("open"): var k := int(a.get("tab", "0")); w.hud.pages.build.cat = k; w.hud.pages.market.tab = k; w.hud.pages.settings.tab = k; w.hud.open(a.open)
	if a.shot.begins_with("worm"): w.effect("emerge", w.terrain.at(Data.erg_center(0)), 0)
	place()
## `--shot tent`: where the tent in the field stands, on the rock of the first outpost towards its rim.
static func _tent_spot(s: Sim) -> Vector2i:
	var c := s.terrain.outposts[1]
	for i in 900:
		var tile := Factory.tile(s.terrain.at(c + Vector2.from_angle(i * 2.4) * (26.0 - i * 0.03))); if s.fac.can_place("tent", tile) == "": return tile
	return Factory.tile(s.terrain.at(c))
func o_hud() -> bool: return a.has("hud")
func place() -> void:
	if _entry.has("place"):
		_scene.call(_entry.place)
		return
	var s: Array = SHOTS.get(a.shot, SHOTS.hub); var e: Vector3 = s[1]; var l: Vector3 = s[2]; if String(a.get("eye", "")).count(",") == 5: var u := String(a.eye).split_floats(","); e = Vector3(u[0], u[1], u[2]); l = Vector3(u[3], u[4], u[5])   # --eye camera, look at
	var g := func(v: Vector3) -> Vector3: return Vector3(v.x, w.terrain.height(v.x, v.z) + maxf(v.y, 0.0), v.z)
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
func tick(dt: float) -> void:
	if _entry.get("played", false):
		t += dt
		return
	if _entry.has("waits"):
		frames += 1
		if frames >= int(a.get("frames", _entry.waits)):
			set_script_done()
		return
	t += dt; frames += 1
	if a.shot in ["sand"]: w.player.pos = w.terrain.at(Vector2(20 - t * 9.0, 262 + t * 3.0)); w.player.ground_speed = 6.0; w.player.body_yaw = 1.2
	if a.shot == "prints" and frames == 4: for i in 60: w.tv.stamp(w.terrain.at(Vector2(30 - i * 0.5, 244 + i * 0.52)), 0.8, 0.13, 0.23, 0.115, 0.05); w.tv.stamp(w.terrain.at(Vector2(4 + i * 0.5, 247 + i * 0.3)), -1.1, 0.5, 0.36, 0.16, 0.07)
	if a.shot == "thopter": _flight(dt)
	place(); if a.shot == "bench": bench(); return
	if _entry.has("tick"):
		_scene.call(_entry.tick)
		return
	if frames >= int(a.get("frames", _entry.get("frames", 26))): set_script_done()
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
## Frames that nobody looks at are not drawn.
func _blind(n: int) -> void:
	RenderingServer.render_loop_enabled = false; for i in n: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
## The pointer goes where that place is in the picture.
func _point(at: Vector3) -> void: get_viewport().warp_mouse(w.player.cam.unproject_position(at))
## Lets time pass, at least one frame, and until they are dressed. The machines of the friends are not here, so what they say they say now. Drawn only at the end.
func _friends(sec: float, seen := false) -> void:
	var e := t + sec
	while true:
		RenderingServer.render_loop_enabled = seen or sec > 0.0 and t > e - 0.35; for q: Sim.P in Net.sim.players.values(): if q.peer != w.my_id: q.stamp = Net.sim.time
		await get_tree().process_frame; if t >= e - 0.001 and w.figs.dressed(): break
	RenderingServer.render_loop_enabled = true
func _go(p: Player, v: float) -> void: p.pos += p.fwd() * v * get_process_delta_time(); p.pos.y = w.terrain.height(p.pos.x, p.pos.z); p.ground_speed = v; p.vel = p.fwd() * v
func _key(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e)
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
