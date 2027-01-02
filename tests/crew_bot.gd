extends "res://tests/client_bot.gd"
## One of the two players of a scene in tests/crew/. tests/crew_pair.gd makes a new one for each scene, in both games.
## Everything that waits is a coroutine: `await` it. What takes too long ends the scene on both sides, so nobody waits for the rest of it.
##   b.w, b.sim              the World, and on the host the Sim. Both start side by side at STAND. No raid, storm or serpent comes by itself
##   b.wait(sec)             b.until(callable, sec, what)   what: the words after "waited 5 s for"
##   b.ok(cond, what)        notes it and goes on
##   b.key(code, down)       b.press(code)   b.click(button)   b.click_on(text, beside)   b.click_at(place on the screen)   b.hold_at(place, down)   b.look_at(pos)   b.walk_to(pos, near, sec)
##   b.friend()              peer id of the other, 0 while they are away
##   b.now()                 seconds by a clock that is the same for both
##   b.mark(name)            b.wait_mark(name, sec)   b.heard(name): has the other one marked that? One mark answers one wait_mark.
##                           Names that begin with _ are the bot's own
##   b.keep(name, value)     b.kept(name): what a scene measured on one side, for the other to compare. Both run on one machine

const STAND := {host = Vector2(-2, 13), guest = Vector2(2, 13)}
const LIMIT := 100.0   ## seconds for a scene. tests/crew.sh ends by force who does not even get that far
signal never   ## what a scene waits for that is over
signal ended(well: bool)
var pair: Node; var part := "host"; var scene := ""; var good := true; var over := false; var _doing := "the game to start"; var _marks := {}
var sim: Sim:
	get: return Net.sim

func _process(dt: float) -> void:
	super(dt); var world_now = get_parent().world; w = world_now if is_instance_valid(world_now) else null   # another one after leaving and coming back
	if t > LIMIT and not over: fail("not over after %d s, waiting for %s" % [LIMIT, _doing]); finish()
func run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; Net.message.connect(_hear); Net.failed.connect(func(why: String): if not over: fail("lost the other game: %s" % why); finish())
	var s: GDScript = load("res://tests/crew/%s.gd" % scene); if s == null or not s.can_instantiate(): fail("tests/crew/%s.gd does not load" % scene); finish(); return
	await until(func(): return w != null, 60, "a world"); print("CREW %s ready" % part)
	if sim: sim.raid_t = 1e9; sim.storm_t = 1e9; sim.rogue_t = 1e9; sim.worm_cd = 1e9
	w.player.pos = w.terrain.at(STAND[part]); w.player.vel = Vector3.ZERO; var other: String = "guest" if part == "host" else "host"
	await until(func(): return w.ents.people.has(friend()) and Vector2(w.ents.people[friend()].pos.x, w.ents.people[friend()].pos.z).distance_to(STAND[other]) < 1.0, 60, "the %s to stand beside" % other); mark("_here"); await wait_mark("_here", 60)
	var scene_: CrewScene = s.new(); await scene_.call(part, self); finish()

## The last of these in a log says where a game stood when it was ended from outside.
func _wait_for(what: String) -> void: if what != _doing: _doing = what; note("...   " + what)
func note(s: String) -> void: print("  %6.1f s  %s" % [t, s])
func fail(what: String) -> void: good = false; step(what, false)
func ok(cond: Variant, what: String) -> bool:
	if not cond: good = false
	return step(what, true if cond else false)
func until(f: Callable, limit: float, what := "something") -> bool:
	_wait_for(what); if await super(f, limit): return true
	fail("waited %s s for %s" % [limit, what]); finish(); await never; return false
## The scene is over for this side. When it went well the game stays until the other one is through with it too.
func finish() -> void:
	if over: return
	over = true; for k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_E, KEY_SPACE, KEY_C, KEY_CTRL, KEY_ALT]: key(k, false)
	print("CREW %s %s" % [part, "OK" if good else "FAILED"]); mark("_done" if good else "_gave_up")
	if good: await super.until(func(): return heard("_done") or friend() == 0, LIMIT)
	await wait(1.0); ended.emit(good)

func press(k: Key) -> void: await tap(k)
func click(b := MOUSE_BUTTON_LEFT) -> void:
	mouse(true, b); for i in 2: await get_tree().process_frame
	mouse(false, b); await get_tree().process_frame
## A real click on the button that says this in the open window. beside: something written on the same card, when there are several.
func click_on(label_: String, beside := "") -> void:
	var at := [Vector2.INF]; await until(func(): var q := _button(label_, beside); var lies: bool = q.is_finite() and q == at[0]; at[0] = q; return lies, 3, "the button \"%s\"" % label_)   # a window that was just made is laid out a frame later
	await click_at(at[0])
func click_at(at: Vector2) -> void: await hold_at(at, true); await hold_at(at, false)
## The left button goes down or up there, by way of `Input` like a real one: a window is not made anew while it is down.
func hold_at(at: Vector2, down: bool) -> void:
	var to: Vector2 = get_viewport().get_final_transform() * at; var m := InputEventMouseMotion.new(); m.position = to; m.global_position = to; Input.parse_input_event(m); Input.flush_buffered_events(); await wait(0.05)
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = to; e.global_position = to; Input.parse_input_event(e); Input.flush_buffered_events(); await wait(0.05)
func _button(label_: String, beside: String) -> Vector2:
	if w.hud.win: for q: Button in w.hud.win.find_children("*", "Button", true, false): if (q.text == label_ or q.text.begins_with(label_ + "  ")) and q.is_visible_in_tree() and not q.disabled and (beside == "" or q.get_parent().find_children("*", "Label", true, false).any(func(l): return l.text == beside)): return q.get_global_transform_with_canvas() * (q.size * 0.5)
	if w.hud.win and beside == "": for q: Button in w.hud.win.find_children("*", "Button", true, false): if q.text == "" and q.is_visible_in_tree() and not q.disabled and q.find_children("*", "Label", true, false).any(func(l): return l.text == label_): return q.get_global_transform_with_canvas() * (q.size * 0.5)   # a card that is a button
	return Vector2.INF
func look_at(pos: Vector3) -> void: await look(pos)
## pos: Vector3 or Vector2 on the ground.
func walk_to(pos: Variant, near := 1.2, limit := 30.0) -> bool:
	var to: Vector2 = pos if pos is Vector2 else Vector2(pos.x, pos.z); _wait_for("the way to %s" % to); if await walk(to, near, limit): return true
	fail("did not get to %s within %s s, stands at %s" % [to, limit, w.player.p2()]); finish(); await never; return false
## The same in both games at the same moment: the one they take turns by, or that of the machine.
func now() -> float: return Net.ms() / 1000.0 if pair.a.has("turns") and not pair.real else Time.get_unix_time_from_system()
func friend() -> int:
	if w: for q in w.st.get("players", []): if q[0] != w.my_id: return q[0]
	return 0

## Marks go as chat messages, so they arrive after everything that was sent before them.
func mark(mark_name: String) -> void: Net.send("chat", ["crew:%s:%s" % [part, mark_name]])
func keep(mark_name: String, what: Variant) -> void: var f := FileAccess.open(OS.get_environment("CREW_DIR").path_join("%s.%s.var" % [scene, mark_name]), FileAccess.WRITE); f.store_var(what); f.close()
func kept(what: String) -> Variant: var f := FileAccess.open(OS.get_environment("CREW_DIR").path_join("%s.%s.var" % [scene, what]), FileAccess.READ); return f.get_var() if f else null
func heard(what: String) -> bool: return _marks.get(what, 0) > 0
func wait_mark(what: String, limit := 30.0) -> void: await until(heard.bind(what), limit, "the mark \"%s\" from the %s" % [what, "guest" if part == "host" else "host"]); _marks[what] -= 1
func _hear(m: String, d: Variant) -> void:
	if m != "chat" or not String(d[1]).begins_with("crew:") or String(d[1]).get_slice(":", 1) == part: return
	var what := String(d[1]).get_slice(":", 2); _marks[what] = _marks.get(what, 0) + 1
	if what == "_gave_up" and not over: over = true; print("CREW %s stops: the other side gave up while this one waited for %s" % [part, _doing]); await wait(0.2); ended.emit(false)
