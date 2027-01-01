extends Node
## The camera for pictures, see features/lens.gd. Run by tests/client.gd.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
class Clock extends Node:   ## goes on while the world of a test waits
	var t := 0.0
	func _init() -> void: process_mode = Node.PROCESS_MODE_ALWAYS
	func _process(dt: float) -> void: t += dt / maxf(Engine.time_scale, 0.01)
var clock := Clock.new()
func _ready() -> void: add_child(clock)
func seconds(x: float) -> void: var e := clock.t + x; while clock.t < e: await get_tree().process_frame
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func world() -> World:
	ok(Net.host({seed = 5, crew = 0, name = "unit"}, false) == "", "a game"); var s: Sim = Net.sim; s.raid_t = 1e9; s.threat = -1e9; s.parts.strongholds._look()
	var d := s.welcome(1); d.you = 1; d.pos = s.players[1].pos; var w := World.new(); add_child(w); w.setup(d); return w
func leave(w: World) -> void: Net.stop(false); w.free()
func key(k: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; Input.parse_input_event(e); Input.flush_buffered_events()
func tap(k: Key) -> void: key(k, true); key(k, false)

func test_lens_waits_and_goes_on() -> void:
	var w := world(); await seconds(0.5); var p := w.player; var f: Feature = w.feature("lens"); var h = w.hud
	var view := p.cam.global_position; tap(KEY_F9); await frames(3); ok(f.active and h.frozen and Net.halt and get_tree().paused, "alone the world waits")
	ok(f.eye.distance_to(view) < 0.3, "from where you looked: %s %s" % [f.eye, view]); ok(not p.control and not p.camera_owned and not p.inside(), "you stand, seen from outside"); ok(not h.root.visible and f.panel.is_visible_in_tree(), "only the camera's own panel")
	var t: float = Net.sim.time; await seconds(0.5); ok(Net.sim.time == t, "not one tick")
	key(KEY_W, true); await seconds(1.0); key(KEY_W, false); var went: float = f.eye.distance_to(view); ok(went > 2.0, "it flies: %.1f m" % went); ok(p.pos.distance_to(Net.sim.players[1].pos) < 1.0, "and you stay")
	tap(KEY_ESCAPE); await frames(3); ok(not f.active and not h.frozen and not Net.halt and not get_tree().paused, "Esc leads back"); ok(h.win == null, "into the game, not to the menu"); ok(p.control and p.camera_owned and not p.filmed and h.root.visible and p.cam.attributes == null, "all as it was")
	await seconds(0.3); ok(Net.sim.time > t and p.cam.global_position.distance_to(view) < 0.5, "and the world goes on")
	tap(KEY_F9); await frames(2); tap(KEY_F9); await frames(2); ok(not f.active and not Net.halt, "its own key ends it too"); leave(w)

func test_lens_hour_leash_ground() -> void:
	var w := world(); await seconds(0.5); var f: Feature = w.feature("lens"); var was: float = w.sky.clock; f.start(); await frames(2)
	ok(absf(f._rows.hour[0].value / 24.0 - was) < 0.01, "it starts at the present hour"); f._rows.hour[0].value = 19.0; await frames(3); ok(absf(w.sky.clock - 19.0 / 24.0) < 0.001 and f._rows.hour[1].text == "19:00", "your own hour: %f %s" % [w.sky.clock, f._rows.hour[1].text])
	ok(absf(w.sky.sun.global_basis.z.dot(w.sky.sun_dir()) - 1.0) < 0.01 or w.sky.sun_dir().y <= -0.03, "the sun stands where it says, and with it the shadows")
	f.stop(); ok(w.hour < 0.0 and absf(w.sky.clock - w.st.clock) < 0.001, "and the world's is back")
	f.start(); await frames(2); var body: Vector3 = w.player.pos + Vector3.UP * 1.6
	f.eye = body + Vector3(500, 30, 0); await frames(3); ok(f.eye.distance_to(body) <= f.LEASH + 0.5, "on the leash: %.0f m" % f.eye.distance_to(body))
	f.eye = body + Vector3(5, -20, 0); await frames(3); ok(f.eye.y >= w.terrain.height(f.eye.x, f.eye.z) + 0.2, "over the ground")
	ok(absf(f.mm - f.mm_of(Settings.v.fov)) < 0.01 and absf(w.player.cam.fov - Settings.v.fov) < 0.01, "your field of view to begin with: %f mm" % f.mm)
	f._rows.lens[0].value = 1.0; await frames(2); ok(is_equal_approx(f.mm, 200.0) and w.player.cam.fov < 11.0, "a long lens: %f" % w.player.cam.fov)
	var a: CameraAttributesPractical = w.player.cam.attributes; ok(not a.dof_blur_near_enabled and not a.dof_blur_far_enabled, "all sharp as it comes")
	f._rows.focus[0].value = 0.3; f._rows.blur[0].value = 1.0; await frames(2); ok(a.dof_blur_near_enabled and a.dof_blur_far_enabled and a.dof_blur_near_distance < f.dist and a.dof_blur_far_distance > f.dist, "blur before and behind what is focused")
	var wide: float = a.dof_blur_far_distance - a.dof_blur_near_distance; f._rows.focus[0].value = 0.6; await frames(2); ok(not a.dof_blur_far_enabled or a.dof_blur_far_distance - a.dof_blur_near_distance > wide, "the farther, the more is sharp")
	w.player.pitch = -1.0; f.eye = body + Vector3.UP * 4.0; f.pitch = -1.5; await frames(2); tap_left(); await frames(2); ok(absf(f.dist - 4.0) < 2.5, "a click focuses on what is in the middle: %f" % f.dist)
	f.stop(); leave(w)
func tap_left() -> void:
	for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = get_viewport().get_visible_rect().size * Vector2(0.3, 0.5); Input.parse_input_event(e); Input.flush_buffered_events()

func test_lens_with_others_and_ends() -> void:
	var w := world(); await seconds(0.5); var f: Feature = w.feature("lens"); var h = w.hud; var p := w.player
	Net.online = true; var t: float = Net.sim.time; f.start(); await seconds(0.5); ok(f.active and not h.frozen and not Net.halt and Net.sim.time > t, "with others the world goes on"); ok(not p.control, "and your body stands")
	w.my_stat()[2] -= 5.0; await frames(3); ok(not f.active and p.control, "hurt: it ends"); Net.online = false
	f.start(); await frames(2); ok(h.frozen, "alone again"); Net.online = true; await frames(3); ok(f.active and not Net.halt and not get_tree().paused, "opened to others meanwhile: the world goes on"); f.stop(); Net.online = false
	p.dead = true; f.start(); ok(not f.active, "not for the dead"); p.dead = false
	Net.online = true; f.start(); await frames(2); p.dead = true; await frames(3); ok(not f.active, "death ends it"); p.dead = false; Net.online = false
	p.control = true; h.open("pause"); await frames(2); h.open("journal"); await frames(2)
	var b: Array = h.win.find_children("*", "Button", true, false).filter(func(x): return x.text == "Camera"); ok(b.size() == 1, "in the journal")
	if b: b[0].pressed.emit(); await frames(3); ok(f.active and h.win == null and h.frozen, "which starts it")
	h.pad_back(); await frames(2); ok(not f.active and h.win == null and not Net.halt, "B leads into the game")
	f.start(); h.pad_do("pause", true); await frames(2); ok(not f.active and h.win == null, "so does Menu")
	f.start(); h.pad_do("map", true); ok(f.active and f._bare, "View hides the panel"); h.open("map"); await frames(2); ok(not f.active and h.tab == "map", "a window ends it"); h.close()
	f.start(); await frames(2); leave(w); ok(not Net.halt and not get_tree().paused, "leaving the world while it is on")

func test_lens_files() -> void:
	var dir := "user://lens_test"; DirAccess.make_dir_recursive_absolute(dir); var made := []
	for i in 3: var p := HUD_.picture_path(dir); ok(not p in made and not FileAccess.file_exists(p), "a name of its own: " + p); made.append(p); FileAccess.open(p, FileAccess.WRITE).store_8(1)
	for p: String in made: DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(dir)
const HUD_ := preload("res://scripts/client/hud.gd")
