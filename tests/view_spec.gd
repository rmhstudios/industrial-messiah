extends "res://tests/spec.gd"
## What several tests of what the player sees and touches use. A helper that one file alone needs stands in that file.

const Door := preload("res://tests/door.gd")

## As much of a client as being held needs, on the land of a real sim.
class Hall:
	var terrain: Terrain; var fac: Factory; var figs = self; var nat := NativeFigures.new(); var ents := EntView.new(); var player := Player.new(); var garden := {level = -99.0}; var hud = self; var tempo = self; var sky = self; var clock := 0.5; var slow := 1.0; var my_id := 1; var st := {techs = {}}; var looks := {}
	func wear(_fig: int, _look: PackedByteArray, _key: Variant) -> void: pass
	func undress(_fig: int) -> void: pass
	func on_build(_t: String) -> void: pass
	func has_gear(_k: String, _id := 0) -> bool: return false
	func feature(_id: String) -> Feature: return null
	func busy() -> Feature: return null
	func full() -> bool: return false
	func strike(_k: int) -> void: pass
	func gasps() -> void: pass
	func dry(_at: Vector3) -> bool: return false
## Eight are a crew. A game that crashed holds its line to the host for up to 40 s, and whoever plays it still comes back at once. A ninth is told why not.
func _guest(port: int, name_: String, id: String, word := "") -> Array:
	var g: Node = load("res://scripts/net.gd").new(); var hall := Node.new(); hall.name = "Guest_%d" % get_child_count(); add_child(hall); get_tree().set_multiplayer(SceneMultiplayer.new(), hall.get_path()); g.name = "Net"; hall.add_child(g); g.my_name = name_; g.who = id; g.key = word
	var said := [""]; g.message.connect(func(m, _d): if m == "welcome": said[0] = "in"); g.failed.connect(func(t): said[0] = t); g.join("127.0.0.1", port); var end := Time.get_ticks_msec() + 6000; while said[0] == "" and Time.get_ticks_msec() < end: await get_tree().process_frame
	return [g, said[0]]
## sec: by the wall and by the clock of the game, whichever takes longer. What fades goes by pictures, 60 to a second, and a busy machine makes fewer.
func _within(sec: float, f: Callable) -> bool:
	var end := Time.get_ticks_msec() + int(sec * 1000); var left := int(sec * 60)
	while Time.get_ticks_msec() < end or left > 0:
		if f.call(): return true
		left -= 1; await get_tree().process_frame
	return false
## You alone in a world with streams, for what needs no friend: {s, w, p, f, go: runs both sides so many seconds, key: a key down or up, put: something built there}
func _shore(at: Vector2) -> Dictionary:
	var s := Sim.new(5); Stage.rich(s, 9, false); s.trust = true; var a := s.join(1, "Asher"); Settings.temp = true; a.pos = s.terrain.at(at); Net.sim = s; Net.ready_peers = {}; var w := World.new(); add_child(w); w.set_process(false)
	s.emit = func(m, d, to = 0): if to in [0, 1] or to < -1: w.on_message(m, d)
	var hi := s.views.welcome(1); hi.you = 1; hi.pos = a.pos; w.setup(hi); var p := w.player; p.control = true; p.weapon = 0; var clock := [0.0]
	var go := func(sec: float, each := Callable(), dt := 0.02) -> void:
		for i in roundi(sec / dt):
			clock[0] += dt; if clock[0] >= 0.0999: clock[0] = 0.0; s.tick(); w.on_message("state", s.views.slow_state())
			for q: Sim.P in s.players.values(): q.stamp = s.time
			if p.on == 0: a.pos = p.pos; a.yaw = p.body_yaw; a.anim = p.anim
			w.ents.crowd(Wire.unpack_people(Wire.pack_people(s.views.player_snapshot()))); w._process(dt); w.hud._frame(dt); if each: each.call()
	var key := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	var put := func(type: String, t: Vector2i, rot := 0) -> Factory.B: var b := s.fac.add(type, t, rot); ok(b != null, "room for %s at %s" % [type, t]); w.placed([b.id, b.type, b.pos, b.rot, b.hp, "", ""], false); return b
	await get_tree().process_frame; go.call(0.3); return {s = s, w = w, p = p, f = w.feature("carry"), go = go, key = key, put = put}
func _leave(r: Dictionary) -> void: Net.sim = null; r.s.emit = func(_m, _d, _p = 0): pass
func beast_(b: Beasts, id: int) -> Vector2: var q := b.herd.row(id); return Vector2(q[1], q[2])
## A world on the day of rest as Ada sees it, with friends: {s, w, p, f, go: both sides for so many seconds, said: what her machine asked for}
func _rest(names: Array, days := 6) -> Dictionary:
	var s := Sim.new(5); s.trust = true; s.raid_t = 1e9; s.storm_t = 1e9; s.days = days; s.clock = 0.4; s.time = days * 1440.0; s.fac.add("shack", Vector2i(-2, -2), 0); Settings.temp = true
	for i in names.size(): var q := s.join(i + 1, names[i]); q.pos = s.terrain.at(Vector2(8.0 + i * 2.0, 12.0)); q.fair = false
	Net.sim = s; Net.ready_peers = {}; var w := World.new(); add_child(w); w.set_process(false); var said := []; var hi := s.views.welcome(1); hi.you = 1; hi.pos = s.players[1].pos; w.setup(hi); var p := w.player; p.control = true
	s.emit = func(m, d, to = 0): said.append([m, d, to]); if to in [0, 1] or to < -1: w.on_message(m, d)
	var clock := [0.0]; var go := func(sec: float, dt := 0.02) -> void:
		for i in roundi(sec / dt):
			clock[0] += dt; var a: Sim.P = s.players[1]
			if clock[0] >= 0.0999: clock[0] = 0.0; s.tick(); w.on_message("state", s.views.slow_state()); w.ents.snapshot(s.time, s.views.ent_snapshot(), 1, 1)
			for q: Sim.P in s.players.values(): q.stamp = s.time
			if p.vehicle or p.worm: a.steer = Vector3(p.vpos.x, p.vy, p.vpos.y); a.steer_yaw = p.vyaw
			elif p.on == 0: a.pos = p.pos; a.yaw = p.body_yaw
			w.ents.crowd(Wire.unpack_people(Wire.pack_people(s.views.player_snapshot()))); w._process(dt); w.hud._frame(dt)
	var key := func(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
	await get_tree().process_frame; go.call(0.3); return {s = s, w = w, p = p, f = w.feature("games"), go = go, said = said, key = key}
func _words(c: Node) -> String: return "\n".join(c.find_children("*", "Label", true, false).map(func(l): return l.text))

var update: Update   ## a menu asks the node it hangs under, as main has it
## The clock of the game and not of the wall: tests/run.sh gives every picture the same step, so a slow machine takes longer and plays the same.
var _now := 0.0
class Clock extends Node:   ## goes on while the world of a test waits. By itself: the worlds hang under the test and would go on with it
	func _init() -> void: process_mode = Node.PROCESS_MODE_ALWAYS
	func _process(dt: float) -> void: get_parent()._now += dt / maxf(Engine.time_scale, 0.01)
func _ready() -> void: add_child(Clock.new())
func now() -> int: return int(_now * 1000.0)
func seconds(x: float) -> void: var e := now() + int(x * 1000.0); while now() < e: await get_tree().process_frame
func frames(k: int) -> void: for i in k: await get_tree().process_frame
## A world as a host has it. `late`: with everything learnt, and stores full.
func world(late := false) -> World:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.feuds.still = true; s.raid_t = 1e9; s.parts.strongholds._look()   # nobody comes, so nobody holds any ground
	if late:
		s.old_hub(); s.level = Data.PROPHECIES.size() - 1; s.credits = 1e8; for t in Data.TECHS.keys() + Data.TROPHIES.keys(): s.techs[t] = true
		for k in Data.ITEMS: s.storage[k] = 200
	var d := s.views.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d); return w
func leave(w: World) -> void: Net.stop(false); w.free()
func scripts(at := "res://scripts") -> PackedStringArray:
	var r := PackedStringArray(); for d in DirAccess.get_directories_at(at): r.append_array(scripts(at + "/" + d))
	for f in DirAccess.get_files_at(at): if f.ends_with(".gd"): r.append(at + "/" + f)
	return r
## Everything a pattern's first group finds in the scripts, each once -> where.
func found(pattern: String, at := "res://scripts") -> Dictionary:
	var x := RegEx.create_from_string(pattern); var r := {}
	for f in scripts(at): for m in x.search_all(FileAccess.get_file_as_string(f)): r[m.get_string(1)] = f.get_file()
	return r
func _put_file(f: String, t: String) -> void: var o := FileAccess.open(f, FileAccess.WRITE); o.store_string(t); o.close()
## Pictures given by hand, each of another length, as a busy machine has them. By the clock of tests/run.sh all of them are a sixtieth, and what takes that
## for granted is not seen. `each`: moves things on by one tick of the host. A call of what this gives is one picture, and says how long it was.
func uneven_(w: World, each := Callable()) -> Callable:
	var count := [0, 0.0]; w.set_process(false); Net.set_process(false); Net._acc = 0.0
	return func() -> float:
		var dt: float = [0.008, 0.05, 0.021, 0.034][count[0] % 4]; count[0] += 1; count[1] += dt
		while count[1] >= Data.TICK:
			count[1] -= Data.TICK; if Net.sim.players.has(2): Net.sim.players[2].stamp = Net.sim.time
			if each.is_valid(): each.call()
			Net._process(Data.TICK)
		w._process(dt); return dt

func key_(k: Key, down: bool) -> void: var v := InputEventKey.new(); v.physical_keycode = k; v.keycode = k; v.pressed = down; Input.parse_input_event(v); Input.flush_buffered_events()
## [world, its rules, the hull, you, what the host knows of you, the feature, until: waits for something while your friends' machines go on]. The hull stands on the plateau and has a driver.
func hull_() -> Array:
	var w := world(); await frames(3); var s: Sim = Net.sim; s.worm_cd = 1e9; s.storm_t = 1e9; var e := s.spawn("harvester", Vector2(60, 60), "behemoth"); e.maxhp = 1e6; e.hp = 1e6; e.quiet = 1e9; e.yaw = 0.7; e.state = "idle"; s.join(2, "Benjamin"); e.driver = 3; s.join(3, "Cy").vehicle = e.id
	var until := func(k: Callable, most := 4.0) -> bool:
		var end := now() + int(most * 1000.0); while not k.call() and now() < end: s.players[2].stamp = s.time; await get_tree().process_frame
		return k.call()
	w.player.weapon = 0; w.player.control = true; ok(await until.call(func(): return w.ents.view.has(e.id)), "it is there"); await frames(2); return [w, s, e, w.player, s.players[1], w.feature("village"), until]
## Where somebody is seen on it.
func on_(w: World, e: Sim.Ent, at: Vector3) -> Vector3: return (w.ents.view[e.id].node as Node3D).transform.affine_inverse() * at
func to_(w: World, e: Sim.Ent, q: Vector3) -> Vector3: return (w.ents.view[e.id].node as Node3D).transform * q

## Places where the Behemoth can stand, [where, yaw]: on the plateau or in the fields.
func stands_(s: Sim, count: int, fields: bool, seed_: int) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = seed_; var l := []
	while l.size() < count:
		var at := Vector2.from_angle(r.randf() * TAU) * (r.randf_range(140, 900) if fields else r.randf_range(50, 190)); var yaw := r.randf() * TAU; var h: float = s.terrain.height(at.x, at.y); if s.terrain.is_rock(at.x, at.y) == fields: continue
		if not [38.5, 19.0, -19.0, -38.5].any(func(k): return absf(s.terrain.height(at.x - sin(yaw) * k, at.y - cos(yaw) * k) - h) > 12.7): l.append([at, yaw])   # steeper it does not climb
	return l
## Puts it there, and you on the ground four metres behind its tail, looking at it. Where the tail stands in a slope: behind where the stair comes out of it.
func set_(h: Array, to: Array) -> void:
	var w: World = h[0]; var e: Sim.Ent = h[2]; var p: Player = h[3]; var v: Dictionary = w.ents.view[e.id]; e.pos = to[0]; e.yaw = to[1]; e.to = to[0]; v.pos = to[0]; v.yaw = to[1]; w.ents.ride.forget(e.id); v.node.transform = w.ents.ride.sit(e.id, to[0], to[1], w.ents.TRACKS.behemoth.feet, 0.016)
	h[5]._hull = 0; h[5]._long = 0.0; if p.on: Net.sim.seats.let_go(h[4], p.pos)
	p.seating.be_held(0, 0, p.pos); behind_(h, 4.0)
func behind_(h: Array, far: float) -> void:
	var p: Player = h[3]; var x: Transform3D = h[0].ents.view[h[2].id].node.transform; var tie := x * Deck.LADDER; var yaw := x.basis.get_euler().y; var q := Deck.LADDER; while q.z > 20.0 and tie.y < h[0].terrain.height(tie.x, tie.z): q.z -= 0.2; q.y = Deck.stair_y(q); tie = x * q
	p.pos = tie + Vector3(sin(yaw), 0, cos(yaw)) * far; p.pos.y = h[0].terrain.height(p.pos.x, p.pos.z); p.vel = Vector3.ZERO; p.grounded = true; p.yaw = yaw; h[5]._shy = 0.0; h[4].pos = p.pos
var _id := 1 << 21
func stand_(w: World, type: String, at: Vector2i, rot := 0) -> Factory.B: _id += 1; w.placed([_id, type, at, rot, 1.0, "", ""], false); return w.fac.all[_id]
## One picture of a body on foot that wants to go that way, as PlayerWalk.physics has it. -> does it stand?
func pace_(w: World, way: Vector3, jump := false, dt := 0.05) -> bool:
	var p := w.player; w.ents.now += dt; if p.grounded and jump: p.vel.y = 6.8; p.grounded = false
	p.vel = Vector3(way.x, p.vel.y - Player.G * dt, way.z); p.walls.slide(way * dt); var step := p.walls.rise(p.vel.y * dt); var f: float = p.ground.surface(p.pos, step)[0]
	p.grounded = p.pos.y <= f or p.grounded and p.pos.y - f < 0.45 and p.vel.y <= 0.0; if p.grounded: p.pos.y = f; p.vel.y = 0.0
	return p.grounded
func put_(w: World, at: Vector3) -> void: var p := w.player; p.pos = at; p.vel = Vector3.ZERO; p.grounded = false; p.feet.loose = 0; p.feet._ask = -1e9

## One key, down and up, as the window hears it. `letter`: what it writes.
func tap_(k: Key, letter := "", shift := false) -> void:
	for down in [true, false]: var v := InputEventKey.new(); v.physical_keycode = k; v.keycode = k; v.pressed = down; v.shift_pressed = shift; v.unicode = letter.unicode_at(0) if letter and down else 0; Input.parse_input_event(v)
	Input.flush_buffered_events(); await frames(2)

## Everything the console said since it was last asked.
func said_() -> String: var t := "\n".join(Con.log.map(func(q): return q[0])); Con.wipe(); return t
## A folder of its own for each process: others run tests beside this one.
var CFG_ := "user://cfg_test_%d/" % OS.get_process_id()
func wipe_() -> void:
	for f in DirAccess.get_files_at(CFG_) if DirAccess.dir_exists_absolute(CFG_) else PackedStringArray(): DirAccess.remove_absolute(CFG_ + f)
	DirAccess.remove_absolute(CFG_)
func con_(cheats := false) -> World:
	ConCommands.dir = CFG_; wipe_()
	ConCommands.binds.clear(); Con.c.aliases.clear(); var w := world(); await frames(3); if cheats: Con.run("sv_cheats 1"); ok(Con.c.on("sv_cheats"), "cheats are on")
	said_(); return w
## You stand on open ground with full stores, eyes on what you are told to.
func masons_() -> Array:
	var w := world(true); await frames(3); var s: Sim = Net.sim; var p := w.player; for k in Data.ITEMS: s.storage[k] = 500
	p.pos = w.terrain.at(Vector2(81, 81)); p.vel = Vector3.ZERO; s.players[1].pos = p.pos; p.view.first_person = true; await seconds(0.7)
	var look := func(b: Factory.B) -> void:
		for i in 12: var d := w.terrain.at(b.center()) + Vector3.UP * (0.15 if Factory.beltlike(b) else 0.8) - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = asin(clampf(d.normalized().y, -1.0, 1.0)); await frames(1)
	var put := func(type: String, at: Vector2i, rot := 0) -> Factory.B: s.request(1, "build", [type, at, rot]); await frames(1); return w.fac.at(at)
	return [w, s, p, w.feature("trowel"), look, put]
## `masons_` with everything that stands put straight into the client's world, so that no place is too picky for it.
func copiers_() -> Array:
	var h: Array = await masons_(); var w: World = h[0]; var s: Sim = h[1]; s.gifts.clear(); w.st.gifts = {}; var f = w.feature("copy")
	var aim := func(at: Vector3) -> void:
		for i in 12: var d := at - w.player.cam.global_position; w.player.yaw = atan2(-d.x, -d.z); w.player.pitch = asin(clampf(d.normalized().y, -1.0, 1.0)); await frames(1)
	return [w, s, w.player, f, aim]
## Where to look at it from the open ground south of it.
func spot_(w: World, b: Factory.B) -> Vector3:
	if b.kind != "shell": return w.terrain.at(b.center()) + Vector3.UP * (0.15 if Factory.beltlike(b) or b.type == "track" else 0.8)
	var at := w.terrain.at(b.center()); at.y = b.level + [0.02, Data.ROOM_H, 2.0][b.def.layer]; return at

func buttons_(c: Control) -> Dictionary:
	var r := {}; for b in c.find_children("*", "Button", true, false): r[b.text if b.text else b.tooltip_text] = b
	return r
func _tap_key(code: int, down := true) -> void:
	var e: InputEvent; if code < 16: e = InputEventMouseButton.new(); e.button_index = code; e.position = Vector2(-50, -50)
	else: e = InputEventKey.new(); e.physical_keycode = code
	e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
## [world, its rules, the part, the feature]. A crew that may bargain, with talents and a trade mast, and no raid before it.
func table_() -> Array:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.parts.leaders.plain = true; s.parts.opinions.still = true; s.parts.demands.still = true; s.parts.feuds.still = true; s.raid_t = 1e9; s.storm_t = 1e9; s.rogue_t = 1e9; s.level = 9; s.credits = 1e9
	s.fac.add("mast", Vector2i(30, 30), 0)
	var d := s.views.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d)
	await frames(3); var p: Parley = s.parts.parley; var f = w.feature("parley"); ok(w.fac.trading() and f.shut_(1) == "", "they listen: %s" % f.shut_(1)); f.state(p.state())
	return [w, s, p, f]
func leave_(w: World) -> void: Net.stop(false); w.free()
