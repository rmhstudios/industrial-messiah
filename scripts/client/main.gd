extends Node
## Entry point. Parses command line flags, shows the menu, creates the World when a session starts.
## Flags after `--`: --server [--port N --crew 0|1 --name S --load SAVE --fresh], --join IP, --host x (open expedition for tests), --name S, --nosave, --shot NAME --out FILE, --menushot PAGE, --pad x|letters, --trailer PART

var world: World; var menu; var args := {}

func _ready() -> void:
	var u := OS.get_cmdline_user_args(); var i := 0
	while i < u.size():
		if u[i].begins_with("--"): var v := u[i + 1] if i + 1 < u.size() and not u[i + 1].begins_with("--") else ""; args[u[i].trim_prefix("--")] = v
		i += 1
	Net.message.connect(_on); Net.failed.connect(_failed)
	if Discord.app_id() != "" and not args.has("server") and not args.has("shot") and not args.has("trailer"): var dc := Discord.new(); dc.main = self; add_child(dc)
	if args.has("nosave"): Settings.temp = true
	if args.has("server"):
		Net.dedicated = true; var o := {crew = clampi(int(args.get("crew", "1")), 0, 1), name = args.get("name", "Dedicated")}; if args.has("load"): o.save = args.load
		if not args.has("load") and not args.has("fresh") and not Settings.temp and Saves.exists(o.name): o.save = o.name   # started again: go on
		var e := Net.host(o, true, int(args.get("port", str(Net.PORT)))); print("SERVER ", "listening on UDP %s, seed %d" % [args.get("port", str(Net.PORT)), Net.sim.seed] if e == "" else e); if e != "": get_tree().quit(1)
		if e == "" and args.has("rich"): Stage.rich(Net.sim)
		if e == "" and args.has("giants"): Stage.parade(self, Net.sim)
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
	if args.has("host"): Net.my_name = args.get("name", "Host"); Net.host({seed = 5, crew = 1, name = "test"}, true, int(args.get("port", str(Net.PORT)))); return
	if args.has("join"): Net.my_name = args.get("name", "Worker"); Net.join(args.join); return
	_menu()
	if args.get("bot", "") == "pad": add_child(load("res://tests/pad_bot.gd").new()); return   # starts in the menu and lands by itself
	if args.has("past"): menu.past = args.past
	if args.has("menushot"): menu.go(args.menushot, false); for k in 14: await get_tree().process_frame
	if args.get("pad", "") == "letters": Pad.type(Pad._targets(menu.panel).filter(func(c): return c is LineEdit)[0]); for k in 6: await get_tree().process_frame
	if args.has("menushot"): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(args.out); print("SHOT menu"); get_tree().quit()

func _menu() -> void:
	if ResourceLoader.exists("res://scripts/client/menu.gd"): menu = load("res://scripts/client/menu.gd").new(); add_child(menu)
func _on(m: String, d: Variant) -> void:
	if m != "welcome": return
	if menu: menu.queue_free(); menu = null
	if world: world.queue_free()
	var film = load("res://tools/trailer/shots.gd").new() if args.has("trailer") else null; if film: film.a = args; film.prepare(Net.sim)
	if film: var q: Vector3 = d.pos; d = Net.sim.welcome(); d.you = 1; d.pos = q
	if args.has("shot") and not args.has("state"): Director.prepare(args)
	if args.has("shot"): var you: int = d.you; var p: Vector3 = d.pos; d = Net.sim.welcome(); d.you = you; d.pos = p
	world = World.new(); world.name = "World"; add_child(world); world.setup(d)
	if args.get("bot", "") == "pad": return
	if args.has("bot"): var bot = load("res://tests/client_bot.gd").new() if load("res://tests/client_bot.gd").can_instantiate() else null; if bot == null: get_tree().quit(1); return
	if args.has("bot"): var bot = load("res://tests/client_bot.gd").new(); bot.w = world; bot.mode = args.bot; bot.out = args.get("out", ""); world.add_child(bot)
	if film: film.w = world; world.director = film; world.add_child(film); film.start()
	if args.has("shot"): var dr := Director.new(); dr.w = world; dr.a = args; world.director = dr; world.add_child(dr); dr.start()
## An invitation was accepted: leave what is running (it is saved) and go there.
func follow(at: Array) -> void:
	var e := Net.save_now(); if e != "": Net.sim.toast("Could not save: %s" % e, "bad", 1); return
	Net.stop(false); _failed("Joining"); Net.my_name = Settings.profile.name; Net.join_any(at)
func _failed(t: String) -> void:
	if world: world.queue_free(); world = null
	Pad.mouse(true)
	if menu == null: _menu()
	if menu: menu.notice(t)
	else: print(t)
