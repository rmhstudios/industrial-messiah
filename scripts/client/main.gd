extends Node
## Entry point. Parses command line flags, shows the menu, creates the World when a session starts.
## Flags after `--`: --server [--port N --crew 0|1 --name S --load SAVE --fresh --awake x --password WORD --mic x to try the microphone], --join IP [--password WORD], --host x (open expedition for tests), --name S [--id 16 hex letters, else a named player is nobody known], --nosave, --shot NAME --out FILE, --menushot PAGE [--at 5,20 for the living title, --view for artwork, see TitleScene.view], --pad x|letters, --trailer PART

var world: World; var menu; var args := {}
var scene: World   ## what runs behind the title

func _ready() -> void:
	var u := OS.get_cmdline_user_args(); var i := 0
	while i < u.size():
		if u[i].begins_with("--"): var v := u[i + 1] if i + 1 < u.size() and not u[i + 1].begins_with("--") else ""; args[u[i].trim_prefix("--")] = v
		i += 1
	Net.message.connect(_on); Net.failed.connect(_failed)
	if Discord.app_id() != "" and not args.has("server") and not args.has("shot") and not args.has("trailer"): var dc := Discord.new(); dc.main = self; add_child(dc)
	if args.has("watch"): var wa = load("res://scripts/client/watch.gd").new(); wa.every = float(args.watch); wa.blind = args.has("blind"); add_child(wa)
	if args.has("nosave"): Settings.temp = true
	if args.has("server"):
		Net.dedicated = true; Net.awake = args.has("awake"); var o := {crew = clampi(int(args.get("crew", "1")), 0, 1), name = args.get("name", "Dedicated"), lock = args.get("password", OS.get_environment("MESSIAH_PASSWORD"))}; if args.has("load"): o.save = args.load
		if not args.has("load") and not args.has("fresh") and not Settings.temp and Saves.exists(o.name): o.save = o.name   # started again: go on
		var e := Net.host(o, true, int(args.get("port", str(Net.PORT)))); print("SERVER ", "listening on UDP %s, seed %d" % [args.get("port", str(Net.PORT)), Net.sim.seed] if e == "" else e); if e != "": get_tree().quit(1)
		if e == "" and args.has("rich"): Stage.rich(Net.sim)
		if e == "" and args.has("giants"): Stage.parade(self, Net.sim)
		if args.has("mic"): Voice.trial()
		if e == "" and args.has("savestorm"): Saves.gap = 0; get_tree().process_frame.connect(func(): if not Net.saver.writing(): Net.save())   # tests/saves.sh
		return
	if args.has("preset"): Settings.temp = true; Settings.use_preset(int(args.preset))
	for k in Settings.DEFS: if args.has("set-" + k): Settings.temp = true; Settings.v[k] = str_to_var(args["set-" + k]); Settings.apply()
	if args.has("pad"): Pad.relabel(); Pad._switch(true)   # pictures as with a controller. --pad letters also opens the letters
	if args.has("trailer") and not load("res://tools/trailer/shots.gd").can_instantiate(): get_tree().quit(1); return
	if args.has("trailer"): Settings.temp = true; Net.host({seed = 5, crew = 0, name = "trailer"}, false); return
	if args.has("bot"): Settings.temp = true
	if args.get("bot", "") in ["opening", "play", "tow"]: Net.host({seed = int(args.get("seed", "5")), crew = 0, name = "bot"}, false); return
	if args.has("state"): Settings.temp = true; Net.host({state = FileAccess.open(args.state, FileAccess.READ).get_var()[0], name = "shot"}, false); return
	if args.has("shot"): Settings.temp = true; Net.host({seed = 5, crew = 0, name = "shot"}, false); return
	if args.get("bot", "") == "crew": var cb = load("res://tests/crew_bot.gd").new(); cb.scene = args.scene; cb.part = args.part; add_child(cb)   # not in the world: it may leave one and join again
	Net.who = args.id if args.has("id") else "" if args.has("name") or Settings.temp else Settings.me()   # several games on one machine for a test are several people
	if args.has("host"):
		Net.my_name = args.get("name", "Host"); var e := Net.host({seed = 5, crew = 1, name = "test"}, true, int(args.get("port", str(Net.PORT)))); if e != "": printerr("ERROR: ", e); get_tree().quit(1)
		return
	if args.has("join"): Net.my_name = args.get("name", "Worker"); Net.key = args.get("password", ""); Net.join(args.join); return
	_menu()
	if args.get("bot", "") == "pad": add_child(load("res://tests/pad_bot.gd").new()); return   # starts in the menu and lands by itself
	if args.get("bot", "") == "title": add_child(load("res://tests/title_bot.gd").new()); return
	if args.has("past"): menu.past = args.past
	if args.has("quote"): var ld := Loading.new(); Loading._i = int(args.quote) - 1; add_child(ld); ld.t = 2.0; for k in 4: await get_tree().process_frame
	if args.has("menushot"): menu.past = args.get("past", ""); menu.go(args.menushot, false); if args.has("tab"): menu.glass.go(int(args.tab))
	if args.has("menushot"): for k in 14: await get_tree().process_frame
	if args.get("pad", "") == "letters": Pad.type(Pad._targets(menu.panel).filter(func(c): return c is LineEdit)[0]); for k in 6: await get_tree().process_frame
	if args.has("at"):   # the living title at these seconds, one picture each
		if args.has("view"): TitleScene.view = String(args.view).split_floats(","); menu.visible = false
		while scene == null: await get_tree().process_frame
		for x in String(args.at).split(","):
			while scene.director.t < float(x): get_viewport().disable_3d = scene.director.t < float(x) - 0.3; await get_tree().process_frame
			if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(String(args.out).trim_suffix(".png") + "_%s.png" % x)
	elif args.has("menushot"): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(args.out); print("SHOT menu")
	if args.has("menushot"): get_tree().quit()

func _menu() -> void:
	Settings.calm = true
	if ResourceLoader.exists("res://scripts/client/menu.gd"): menu = load("res://scripts/client/menu.gd").new(); add_child(menu); _live()
## The game itself behind the title. It is built while the painted picture is up. Not on Potato, and not without a screen.
func _live() -> void:
	for i in 3: await get_tree().process_frame
	if scene and Net.sim == null and not Net.online: scene.free(); scene = null   # its simulation was stopped to try another one
	if menu and menu.glass == null and scene and Settings.preset == 0 and not args.has("menushot") and args.get("bot", "") != "title": menu.bg.material.set_shader_parameter("gone", 0.0); menu.bg.show(); Net.stop(false); scene.free(); scene = null; return   # it was only there to be looked at
	if menu and scene == null and Net.sim == null and not Net.online and (args.has("at") or menu.glass and DisplayServer.get_name() != "headless" or args.get("bot", "") == "title" or not args.has("menushot") and Settings.preset != 0 and DisplayServer.get_name() != "headless"): Net.host({seed = 5, crew = 0, name = "title", title = true}, false)
func _title(d: Dictionary) -> void:
	TitleScene.prepare(Net.sim); d.stats = Net.sim.slow_state(); scene = World.new(); add_child(scene); scene.setup(d); var ti := TitleScene.new(); ti.w = scene; scene.director = ti; scene.add_child(ti); ti.start(); Pad.host = menu; Pad.mouse(true); menu.reveal()
func _on(m: String, d: Variant) -> void:
	if m != "welcome": return
	if scene: scene.free(); scene = null
	if Net.title: _title(d); return
	if menu: menu.queue_free(); menu = null
	Settings.calm = false
	if world: world.queue_free()
	var film = load("res://tools/trailer/shots.gd").new() if args.has("trailer") else null; if film: film.a = args; film.prepare(Net.sim)
	if film: var q: Vector3 = d.pos; d = Net.sim.welcome(1); d.you = 1; d.pos = q
	if args.has("shot") and not args.has("state"): Director.prepare(args)
	if args.has("shot"): var you: int = d.you; var p: Vector3 = d.pos; d = Net.sim.welcome(you); d.you = you; d.pos = p
	world = World.new(); world.name = "World"; add_child(world); world.setup(d)
	if args.has("ready"): add_child(load("res://tools/ready.gd").new()); return
	if args.get("bot", "") in ["pad", "title", "crew"]: return
	if args.has("bot"): var bot = load("res://tests/client_bot.gd").new() if load("res://tests/client_bot.gd").can_instantiate() else null; if bot == null: get_tree().quit(1); return
	if args.has("bot"): var bot = load("res://tests/client_bot.gd").new(); bot.w = world; bot.mode = args.bot; bot.out = args.get("out", ""); world.add_child(bot)
	if film: film.w = world; world.director = film; world.add_child(film); film.start()
	if args.has("shot"): var dr := Director.new(); dr.w = world; dr.a = args; world.director = dr; world.add_child(dr); dr.start()
func _failed(t: String) -> void:
	Loading.done(); _live()   # the world it waited for may be gone before it was all shown
	if world: world.queue_free(); world = null
	Pad.mouse(true)
	if menu == null: _menu()
	if menu: menu.notice(t)
	else: print(t)
