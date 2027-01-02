extends Node
## Entry point. Parses command line flags, shows the menu, creates the World when a session starts.
## Flags after `--`: --server [--port N --crew 0|1 --name S --load SAVE --fresh --awake x --password WORD --update x to keep itself up to date --mic x to try the microphone], --join IP [--password WORD], --host x (open expedition for tests), --flood x (its garden is finished and the stores are full, with [--flood-pace N] its flood runs that much faster), --alone x (nobody else can join it), --name S [--id 16 hex letters, else a named player is nobody known], --nosave, --exec "line; line" (for the console, once there is a menu, a world or a server), --shot NAME --out FILE, --menushot PAGE [--at 5,20 [--bare x] [--sky x] [--view ...] for artwork, see tools/trailer/still.gd] [--update coming|ready|byhand], --site URL (in place of rmhstudios.com, for tests), --pad x|letters, --trailer PART

var world: World; var menu; var args := {}
var ahead: Ahead   ## reads files while the menu is up
var returning: Returning   ## null on a server
var update: Update   ## null where the game does not keep itself up to date
var scene: World   ## only for `--at`

func _ready() -> void:
	var u := OS.get_cmdline_user_args(); var i := 0
	while i < u.size():
		if u[i].begins_with("--"): var v := u[i + 1] if i + 1 < u.size() and not u[i + 1].begins_with("--") else ""; args[u[i].trim_prefix("--")] = v
		i += 1
	_introduce(); if DisplayServer.get_name() != "headless": DisplayServer.window_set_title(ProjectSettings.get_setting("application/config/name"))   # a build that reports errors puts "(DEBUG)" behind it
	if args.has("fault"): _fault()
	Net.message.connect(_on); Net.failed.connect(_failed); Online.main = self
	if Discord.app_id() != "" and not args.has("server") and not args.has("shot") and not args.has("trailer"): var dc := Discord.new(); dc.main = self; add_child(dc)
	if args.has("watch"): var wa = load("res://scripts/client/watch.gd").new(); wa.every = float(args.watch); wa.blind = args.has("blind"); add_child(wa)
	if args.has("nosave"): Settings.temp = true
	ConCommands.first = args.get("exec", "")
	if args.has("server"):
		Net.dedicated = true; Net.awake = args.has("awake"); var o := {crew = clampi(int(args.get("crew", "1")), 0, 1), name = args.get("name", "Dedicated"), lock = args.get("password", OS.get_environment("MESSIAH_PASSWORD"))}
		if args.has("seed"): o.seed = int(args.seed)
		if args.has("load"): o.save = Saves.named(args.load) if Saves.named(args.load) != "" else args.load
		if not args.has("load") and not args.has("fresh") and not Settings.temp and Saves.named(o.name) != "": o.save = Saves.named(o.name)   # started again: go on
		var e := Net.host(o, true, int(args.get("port", str(Net.PORT))))
		if e == "": Note.info("SERVER", "listening on UDP %s, seed %d" % [args.get("port", str(Net.PORT)), Net.sim.seed])
		else: Note.error("SERVER", e); get_tree().quit(1)
		if e == "" and args.has("rich"): _staging("stage").rich(Net.sim)
		if e == "" and args.has("flood") and Net.sim.planet == 1: _staging("stage").last_day(Net.sim)
		if e == "" and args.has("giants"): _staging("stage").parade(self, Net.sim)
		if e == "" and args.has("full"): _staging("stage").full(self, Net.sim)
		if args.has("mic"): Voice.trial()
		if e == "": update = Update.make(args); if update: add_child(update)
		if e == "" and args.has("savestorm"): Saves.gap = 0; get_tree().process_frame.connect(func(): if not Net.saver.writing(): Net.save())   # tests/saves.sh
		return
	returning = Returning.new(); returning.main = self; add_child(returning)
	if args.has("preset"): Settings.temp = true; Settings.use_preset(int(args.preset))
	for k in Settings.DEFS: if args.has("set-" + k): Settings.temp = true; Settings.v[k] = str_to_var(args["set-" + k]); Settings.apply()
	if args.has("pad"): Pad.relabel(); Pad.switch_to(true)   # pictures as with a controller. --pad letters also opens the letters
	if args.has("trailer") and not load("res://tools/trailer/shots.gd").can_instantiate(): get_tree().quit(1); return
	if args.has("trailer"): Settings.temp = true; Net.host({seed = 5, crew = 0, name = "trailer"}, false); return
	if args.has("bot") and not args.bot in ["flood", "online"]: Settings.temp = true   # tests/flood.sh looks at the saves
	if args.get("bot", "") in ["opening", "play", "tow"]: Net.host({seed = int(args.get("seed", "5")), crew = 0, name = "bot"}, false); return
	if args.has("state"): Settings.temp = true; Net.host({state = FileAccess.open(args.state, FileAccess.READ).get_var()[0], name = "shot"}, false); return
	if args.has("shot"): Settings.temp = true; Net.host({seed = 5, crew = 0, name = "shot"}, false); return
	if args.get("bot", "") == "crew": var cp = load("res://tests/crew_pair.gd").new(); cp.a = args; add_child(cp); return   # opens and joins its worlds by itself
	Net.who = args.id if args.has("id") else "" if args.has("name") or Settings.temp else Settings.me()   # several games on one machine for a test are several people
	if args.has("host"):
		Net.my_name = args.get("name", "Host"); var e := Net.host({seed = 5, crew = 1, name = Net.my_name if args.has("flood") else "test"}, not args.has("alone"), int(args.get("port", str(Net.PORT)))); if e != "": Note.error("GAME", e); get_tree().quit(1)
		return
	if args.has("join"): Net.my_name = args.get("name", "Worker"); Net.key = args.get("password", ""); Net.join(args.join); return
	_menu()
	if args.get("bot", "") in ["pad", "keys"]: add_child(load("res://tests/%s_bot.gd" % args.bot).new()); return   # they start in the menu and land by themselves
	if args.get("bot", "") == "online": add_child(load("res://tests/online_bot.gd").new()); return   # tests/online.sh tells it what to do
	if args.get("bot", "") == "title": add_child(load("res://tests/title_bot.gd").new()); return
	if args.has("past"): menu.own = Cloud.rows().filter(func(q): return q.title == args.past)[0]
	if args.has("quote"): var ld := Loading.new(); Loading.line = int(args.quote) - 1; add_child(ld); ld.t = 2.0; for k in 4: await get_tree().process_frame
	if args.has("menushot"): menu.go(args.menushot, false); if args.has("tab"): menu.glass.go(int(args.tab))
	if args.has("menushot"): while menu.glass and not (menu.booth and menu.booth.figs.dressed()): await get_tree().process_frame
	if args.has("menushot"): for k in 40 if menu.booth else 14: await get_tree().process_frame
	if args.get("pad", "") == "letters": Pad.type(Pad.targets(menu.panel).filter(func(c): return c is LineEdit)[0]); for k in 6: await get_tree().process_frame
	if args.has("at"):   # tools/trailer/still.gd at these seconds, one picture each
		_still(); while scene == null: await get_tree().process_frame
		for x in String(args.at).split(","):
			while scene.director.t < float(x): get_viewport().disable_3d = scene.director.t < float(x) - 0.3; await get_tree().process_frame
			if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(args.out).trim_suffix(".png") + "_%s.png" % x)
	elif args.has("menushot"): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(args.out); print("SHOT menu")
	if args.has("menushot"): get_tree().quit()

## The first lines of every log: which build this is and what it runs on. The graphics card itself stands in the engine's own line above. The driver takes Windows a moment to tell, so nobody waits for it.
func _introduce() -> void:
	var c: String = ProjectSettings.get_setting("application/config/commit", "")
	var line := "%s%s, %s, %s %s, %s, %d cores, %d GB" % [Data.VERSION, " of " + c if c != "" else ", not a released build", Time.get_datetime_string_from_system(true) + " UTC", OS.get_distribution_name(), OS.get_version(), OS.get_processor_name(), OS.get_processor_count(), roundi(OS.get_memory_info().physical / 1073741824.0)]; Note.info("GAME", line)
	if OS.has_feature("template") and DisplayServer.get_name() != "headless" and not Settings.temp and not args.has("server"): Report.begin(line)
	if args.has("broke"): Report.broke = {line = line}   # for pictures
	if DisplayServer.get_name() == "headless": return
	_preset(); Settings.changed.connect(_preset); WorkerThreadPool.add_task(func(): var d := OS.get_video_adapter_driver_info(); if d.size() > 1: Note.info("GAME", "driver %s %s" % [d[0], d[1]]))
func _exit_tree() -> void:
	if Report.runs(): Tell.errors()
	Report.end()
## `--fault`: a mistake in a script, made on purpose. tests/one.sh looks whether an early build writes it down.
func _fault() -> void: var none: Object = null; none.call("x")
var _was := ""
func _preset() -> void:
	var t: String = (Settings.PRESETS[Settings.preset] if Settings.preset >= 0 else "Custom") + (", automatic" if Settings.auto else ""); if t != _was: _was = t; Note.info("GAME", "preset " + t)

func _menu() -> void:
	Note.info("GAME", "menu")
	if update == null: update = Update.make(args); if update: add_child(update)
	Settings.calm = true; ahead = Ahead.new(); add_child(ahead)
	if ResourceLoader.exists("res://scripts/client/menu.gd"): menu = load("res://scripts/client/menu.gd").new(); add_child(menu); menu.tell()
## The world of tools/trailer/still.gd. Players never get here: the menu is a painting, so that it is there at once.
func _still() -> void:
	still = load("res://tools/trailer/still.gd"); if args.has("view"): still.view = String(args.view).split_floats(",")
	still.bare = args.has("bare"); still.sky = args.has("sky"); menu.visible = false; Net.host({seed = 5, crew = 0, name = "title", title = true}, false)
var still
func _title(d: Dictionary) -> void:
	still.prepare(Net.sim); d.stats = Net.sim.views.slow_state(); scene = World.new(); add_child(scene); scene.setup(d); var ti = still.new(); ti.w = scene; scene.director = ti; scene.add_child(ti); ti.start()
func _on(m: String, d: Variant) -> void:
	if m != "welcome": return
	Note.info("GAME", "garden %d, seed %d, %s" % [d.planet, d.seed, "ours" if Net.sim else "as a guest"])
	var clock: float = world.player.clock if world else 0.0; Net.send("here", [d.seed, clock]); if d.get("over", false): World.onward(d.stats)
	if scene: scene.free(); scene = null
	if Net.title: _title(d); return
	if menu: _begin(d); return
	if d.get("over", false) or world and (Net.keeper or returning and returning.on): _cross(d, clock); return   # into the next garden, or another machine runs this one now
	Settings.calm = false
	if world: world.queue_free()
	var film = load("res://tools/trailer/shots.gd").new() if args.has("trailer") else null; if film: film.a = args; film.prepare(Net.sim)
	if film: var q: Vector3 = d.pos; d = Net.sim.views.welcome(1); d.you = 1; d.pos = q
	var director: GDScript = _staging("director") if args.has("shot") else null
	if director and not args.has("state") and not director.prepare(args):
		get_tree().quit(1)
		return
	var last: bool = args.has("flood") and Net.sim != null and Net.sim.planet == 1; if last: _staging("stage").last_day(Net.sim)
	if args.has("shot") or last: var you: int = d.you; var p: Vector3 = d.pos; d = Net.sim.views.welcome(you); d.you = you; d.pos = p
	if args.has("ready"): World.bare = true; RenderingServer.render_loop_enabled = false   # so it takes a minute and not ten, see tools/ready.gd
	world = World.new(); world.name = "World"; add_child(world); world.setup(d)
	if args.has("ready"): add_child(load("res://tools/ready.gd").new()); return
	_bot()
	if film: film.w = world; world.director = film; world.add_child(film); film.start()
	if director: var dr: Node = director.new(); dr.w = world; dr.a = args; world.director = dr; world.add_child(dr); dr.start()
## What stages a situation or takes its picture lies in staging/, apart from the game, and is loaded only when a flag asks for it.
func _staging(file: String) -> GDScript:
	return load("res://staging/%s.gd" % file)
func _bot() -> void:
	if not args.has("bot") or args.bot in ["pad", "keys", "title", "crew", "online"]: return
	var code = load("res://tests/client_bot.gd"); if not code.can_instantiate(): get_tree().quit(1); return
	var bot = code.new(); bot.w = world; bot.mode = args.bot; bot.out = args.get("out", ""); world.add_child(bot)
## From the menu into a game: the loading picture comes first, then whatever is still on the disk, then the world, piece by piece.
var _coming := 0
func _begin(d: Dictionary) -> void:
	_coming += 1; var me := _coming; Net.hold = true; var l := Loading.open(get_tree()); Ahead.hurry = true
	while l.t < Loading.IN or not ahead.done(): await get_tree().process_frame; if me != _coming or not Net.hold: return
	menu.queue_free(); menu = null; get_viewport().disable_3d = true; Settings.calm = false; if world: world.queue_free(); world = null
	await _raise(d, 0.0)
## clock: of the player, which goes on from world to world, see Net._since.
func _raise(d: Dictionary, clock: float) -> void:
	if next: next.free()   # whoever waits for that one is never woken
	next = World.new(); next.name = "World"; next.player.clock = clock; add_child(next); await next.up(d); world = next; next = null; if DisplayServer.get_name() != "headless": world.add_child(Smooth.new())
	if Net.keeper: Net.keeper.back(world)
	if returning: returning.done(world)
	get_viewport().disable_3d = false; Net.hold = false
## From one garden into the next, see Net.pass_on. The old one goes at once: it would still draw, sound and send. Whoever came so late that they
## have not even seen that one keeps their loading picture.
func _cross(d: Dictionary, clock: float) -> void:
	_coming += 1; if not is_instance_valid(Loading.now) or Loading.now.leaving: Crossing.open(get_tree())
	Voice.over = true; if world: world.free(); world = null
	Net.hold = true; get_viewport().disable_3d = true; await _raise(d, clock); if not World.warms(): Crossing.done(); Loading.done()
	_bot()
var next: World   ## not up yet
func _failed(t: String) -> void:
	if returning: returning.done()
	if t != "": Note.info("GAME", "over: " + t)
	_coming += 1; if next: next.queue_free(); next = null
	Loading.done(); Crossing.done(); Voice.over = false   # the world they waited for may be gone before it was all shown
	if world: world.queue_free(); world = null
	Pad.mouse(true)
	if menu == null: _menu()
	if menu: menu.notice(t)
