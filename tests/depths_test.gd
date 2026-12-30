extends Node
## Under water: when the eye is there, that nothing of it stays behind on any way out, and that it costs nothing above. The real World, moved by hand.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
var w: World; var d: Depths
func open() -> void:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9; var h := s.welcome(1); h.you = 1; h.pos = s.players[1].pos
	w = World.new(); add_child(w); w.setup(h); w.set_process(false); Net.set_process(false); d = w.depths
func close() -> void: Net.set_process(true); Net.stop(false); w.free()
## The eye is there for so many pictures.
func eye(c: Vector3, k := 1) -> void: w.player.cam.global_position = c; for i in k: w.sky.update(); d.update(1.0 / 60.0, c)
## The nearest place with that much water over it. flow: it runs at least so fast.
func wet(from: float, to: float, flow := 0.0) -> Vector3:
	var best := Vector3.INF; var g: float = w.garden.level
	for i in range(-110, 111): for j in range(-110, 111):
		var q := Vector2(i, j) * 8.0; var y: float = g - w.terrain.height(q.x, q.y); if y < from or y > to or flow > 0.0 and w.garden.nat.stream_at(q).length() < flow: continue
		if q.length() < Vector2(best.x, best.z).length() or not best.is_finite(): best = Vector3(q.x, g, q.y)
	return best
## Dry land not far above the water.
func dry() -> Vector3:
	var g: float = w.garden.level; for i in range(8, 110): for k in 16: var q := Vector2.from_angle(k * TAU / 16.0) * i * 8.0; var y: float = w.terrain.height(q.x, q.y) - g; if y > 1.0 and y < 4.0: return Vector3(q.x, g + y, q.y)
	return Vector3.INF
## All of the picture that Depths touches.
func air() -> Array: var e: Environment = w.sky.env; return [e.fog_light_color, e.fog_light_energy, e.fog_density, e.fog_sky_affect, e.fog_height, e.fog_height_density, e.fog_sun_scatter, e.volumetric_fog_density, e.ambient_light_color, e.ambient_light_sky_contribution, w.sky.sun.light_color, w.sky.sun.light_energy]
func same(a: Array, b: Array) -> bool: return range(a.size()).all(func(i): return a[i].is_equal_approx(b[i]) if a[i] is Color else is_equal_approx(a[i], b[i]))
func ears(b: String) -> bool: return AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(b), 0)

func test_depths_where() -> void:
	open(); var lake := wet(4.0, 9.0); var river := wet(1.2, 9.0, 0.25); var land := dry(); ok(lake.is_finite() and river.is_finite() and land.is_finite(), "a lake %s, a river %s and dry land %s" % [lake, river, land])
	for q: Array in [["lake", lake], ["river", river]]: ok(d.covers(q[1] - Vector3(0, 0.3, 0)), "under in the %s" % q[0]); ok(not d.covers(q[1] + Vector3(0, 0.05, 0)), "not above the %s" % q[0]); ok(not d.covers(Vector3(q[1].x, w.terrain.height(q[1].x, q[1].z) - 0.5, q[1].z)), "not in the ground below the %s" % q[0])
	ok(not d.covers(land + Vector3.UP * 1.6), "not on land"); ok(not d.covers(Vector3(land.x, w.garden.level - 3.0, land.z)), "nor in a dry cellar lower than the lakes")
	w.player.within = true; ok(not d.covers(lake - Vector3(0, 2, 0)), "nor in a belly or a hold"); w.player.within = false
	w.garden.lift(land.y + 3.0); ok(d.covers(land + Vector3.UP * 1.6), "under the flood"); ok(not d.covers(Vector3(land.x, land.y - 2.0, land.z)), "but not in a cellar below it"); w.garden.lift(w.terrain.level); ok(not d.covers(land + Vector3.UP * 1.6), "and dry once it is gone")
	w.garden.level = -99.0; ok(not d.covers(Vector3(lake.x, -98.5, lake.z)) and not d.covers(lake - Vector3(0, 2, 0)), "a land without water has none"); w.garden.level = w.terrain.level
	close()

func test_depths_ways_out() -> void:
	var had := AudioServer.get_bus_index("Effects") >= 0; if not had: Sfx._buses()
	open(); var lake := wet(4.0, 9.0); var high := lake + Vector3(0, 1.0, 0); var low := lake - Vector3(0, 2.0, 0); w.garden.level = w.terrain.level; eye(high, 3); var was := air(); ok(d.under == 0.0 and not d.roof.visible and not ears("Effects") and not ears("Music"), "nothing of it above")
	eye(lake - Vector3(0, 0.2, 0)); ok(d.under > 0.0 and d.under < 1.0, "it does not leap: %.2f" % d.under); eye(low, 12); ok(d.under == 1.0 and d.roof.visible and absf(d.roof.position.y - w.garden.level) < 0.001, "under, and there is a surface to look up at")
	ok(w.sky.env.fog_density * Depths.SIGHT > 2.9 and w.sky.env.fog_light_color.b > w.sky.env.fog_light_color.r * 2.0, "the haze closes, blue and green: %s" % w.sky.env.fog_light_color); ok(ears("Effects") and ears("Music"), "dull"); var e: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index("Effects"), 0); var m: AudioEffectLowPassFilter = AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0); ok(e.cutoff_hz < 700.0 and m.cutoff_hz > 2000.0, "the music less: %.0f and %.0f Hz" % [e.cutoff_hz, m.cutoff_hz])
	var v := AudioServer.get_bus_index("Voice"); ok(v >= 0 and AudioServer.get_bus_effect_count(v) == 0 and AudioServer.get_bus_send(v) == &"Master", "voices of friends as ever")
	var near: Color = w.sky.env.fog_light_color; eye(Vector3(lake.x, w.terrain.height(lake.x, lake.z) + 0.3, lake.z), 2); ok(w.sky.env.fog_light_color.get_luminance() < near.get_luminance(), "darker further down")
	w.feature("plagues").view._red = 1.0; eye(low, 2); ok(w.sky.env.fog_light_color.r > w.sky.env.fog_light_color.b * 2.0, "red in the river of blood: %s" % w.sky.env.fog_light_color); w.feature("plagues").view._red = 0.0
	var clear := func(how: String) -> void: ok(d.under == 0.0 and not d.roof.visible and not ears("Effects") and not ears("Music") and w.sky.sunk == 0.0 and same(air(), was), "nothing stays " + how)
	eye(low, 12); eye(high, 12); clear.call("above"); eye(lake + Vector3(90, 40, 0)); eye(lake + Vector3(90, 40, 0)); clear.call("after a leap to a bed or into a vehicle")
	eye(low, 12); ok(d.under == 1.0, "and under again"); w.player.within = true; eye(low, 12); clear.call("in a belly"); w.player.within = false; eye(low, 12); w.garden.level = -99.0; eye(low, 12); clear.call("when the water is gone"); w.garden.level = w.terrain.level
	w.player.dead = true; w.player._camera(0.1); eye(w.player.cam.global_position + Vector3.UP * 30.0, 12); w.player.dead = false; eye(low, 12); ok(Sfx.sunk == 1.0, "under once more"); close()
	ok(Sfx.sunk == 0.0 and not ears("Effects") and not ears("Music"), "and leaving the world down there opens the ears"); if not had: for b in ["Effects", "Music"]: AudioServer.remove_bus(AudioServer.get_bus_index(b))
	open(); ok(d.under == 0.0 and w.sky.sunk == 0.0, "the next world begins in the air"); close()

func test_depths_free() -> void:
	open(); var lake := wet(4.0, 9.0); var c := lake + Vector3(0, 1.6, 0); w.player.pos = lake + Vector3(0, 1, 0); eye(c, 30); var was := air(); var kids := w.get_child_count(); var t := Time.get_ticks_usec(); for i in 2000: d.update(1.0 / 60.0, c)
	var us := (Time.get_ticks_usec() - t) / 2000.0; print("  water: %.1f us a picture above it" % us); ok(us < 250.0, "next to nothing: %.1f us" % us); ok(same(air(), was) and Sfx.sunk == 0.0 and not d.roof.visible and d._rows == 0 and d._heads.is_empty() and w.get_child_count() == kids, "and nothing is touched"); close()

## Your own body and a friend's, by nothing but where they are and how they lie.
func test_depths_bodies() -> void:
	open(); var lake := wet(4.0, 9.0); var p := w.player; var s: Sim = Net.sim; p.puppet = true; var b := s.join(2, "Benjamin"); b.pos = lake - Vector3(2.0, 3.4, 0); b.anim = Figures.SWIM; s.players[1].pos = p.pos; p.pos = lake - Vector3(0, 3.6, 0); p.anim = Figures.SWIM; p.ground_speed = 2.0; var sees: Vector3 = lake + Vector3(1.0, 3.0, 1.0)
	var body := func(k: int, c: Vector3) -> void: for i in k: b.stamp += 1.0 / 60.0; w.ents.crowd(s.player_snapshot()); w.ents.update(1.0 / 60.0); w.ents.own(1.0 / 60.0); w.figs.update(1.0 / 60.0, c, 0.0, 1.0 / 60.0); eye(c)
	body.call(40, sees); ok(w.me().act == Figures.SWIM and w.ents.people[2].act == Figures.SWIM and d._rows == 8, "who is below is a shade in the water from above: %d rows" % d._rows); ok(w.garden._wet.get_shader_parameter("divers") == 8, "and the river draws it")
	var spent := func(kind: String) -> int: return w.fx._pool[kind].filter(func(e): return e.position.distance_to(lake) < 12.0).size()
	ok(spent.call("bubbles") + spent.call("breath") == 0, "no bubbles for whom is not there to see them"); var by := lake + Vector3(3.0, -2.0, 0.0); body.call(2, by); ok(d._rows == 0 and w.garden._wet.get_shader_parameter("divers") == 0, "down there one sees the body itself"); ok(spent.call("bubbles") == 2, "the plunge: %d" % spent.call("bubbles"))
	body.call(330, by); var calm: int = spent.call("breath"); ok(calm >= 2 and calm <= 8 and spent.call("bubbles") == 2, "a breath now and then: %d" % calm); p.anim = Figures.DODGE; body.call(20, by); ok(spent.call("bubbles") >= 3 and spent.call("bubbles") <= 5, "a dash draws many: %d" % spent.call("bubbles"))
	p.anim = Figures.SWIM; p.pos.y = lake.y - 0.9; b.pos.y = p.pos.y; body.call(60, by); var many: int = spent.call("bubbles") + spent.call("breath"); body.call(300, by); ok(spent.call("bubbles") + spent.call("breath") == many and d._heads.is_empty(), "none from whose head is out"); p.anim = 0; close()

## A real body, with real keys: in through its own eyes and out again. Every crossing is seen and heard once, and resting at the top is no crossing.
func test_depths_swims() -> void:
	open(); var lake := wet(4.0, 9.0); var p := w.player; p.control = true; p.first_person = true; p._in = 1.0; p.yaw = 0.0; p._yaw = 0.0; p.pos = lake - Vector3(0, Data.SWIM.eyes, 0); p.vel = Vector3.ZERO; p.grounded = false; var x := {turns = 0, was = false, flat = 0}
	var press := func(k: Key, on: bool) -> void: var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = on; Input.parse_input_event(e); Input.flush_buffered_events()
	var go := func(sec: float) -> void: for i in roundi(sec * 60.0): p.tick(1.0 / 60.0); d.update(1.0 / 60.0, w.cam_pos()); x.turns += int(d._wet != x.was); x.was = d._wet; x.flat = 0 if d.under in [0.0, 1.0] else x.flat + 1
	go.call(2.0); ok(p.swims and d.under == 0.0 and x.turns == 0, "resting at the top one is in the air: %d" % x.turns); press.call(KEY_CTRL, true); go.call(1.5); press.call(KEY_CTRL, false); ok(d.under == 1.0 and x.turns == 1 and d.roof.visible, "dived: once through it, %d" % x.turns)
	press.call(KEY_SPACE, true); go.call(5.0); press.call(KEY_SPACE, false); go.call(1.5); ok(d.under == 0.0 and x.turns == 2 and x.flat == 0 and not d.roof.visible and w.sky.sunk == 0.0, "and up: %d times in all" % x.turns); close()
