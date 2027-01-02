class_name World
extends Node3D
## The client's view of one planet. Owns the views, routes server messages to them, runs the frame.

var terrain: Terrain; var spice: SpiceField; var fac: Factory; var claims: Array = []; var st := {}; var obj := [0, 0.0]; var crew := 0; var planet := 1; var my_id := 1
var aura: Aura; var garden := Garden.new(); var tv := TerrainView.new(); var sky := SkyView.new(); var builds := BuildView.new(); var figs := Figures.new(); var fx := Fx.new(); var ents := EntView.new(); var player := Player.new(); var hud; var post := ColorRect.new(); var rt
var stuck := {}   ## machines that stand still: id -> reason, see NativeFactory.stuck
var solid: NativeSolid; var pool: Pool; var depths: Depths; var guess := Guess.new(); var blows: Array = []   ## blows: what was struck at us and is not yet on screen
var titles := {}   ## peer -> [what stands over them instead of their name, metres above, colour]
var ambient: GPUParticles3D; var drifting: Array[GPUParticles3D] = []   ## petals, then motes
const FEATURES := {   ## id -> script of what a feature shows and asks, see Feature. Earlier ones are asked first and stand first in the pause menu. One row for each
	duel = "res://scripts/client/features/duel.gd",
	bearer = "res://scripts/client/features/bearer.gd",
	watchmen = "res://scripts/client/features/watchmen.gd",
	votes = "res://scripts/client/features/votes.gd",
	scapegoat = "res://scripts/client/features/scapegoat.gd",
	chronicles = "res://scripts/client/features/chronicles.gd",
	callings = "res://scripts/client/features/callings.gd",
	fruit = "res://scripts/client/features/fruit.gd",
	boons = "res://scripts/client/features/boons.gd",
	hulls = "res://scripts/client/features/hulls.gd",
	jawbone = "res://scripts/client/features/jawbone.gd",
	arms = "res://scripts/client/features/arms.gd",
	writings = "res://scripts/client/features/writings.gd",
	plagues = "res://scripts/client/features/plagues.gd",
	bells = "res://scripts/client/features/bells.gd",
	chariots = "res://scripts/client/features/chariots.gd",
	lazarus = "res://scripts/client/features/lazarus.gd",
	cords = "res://scripts/client/features/cords.gd",   # before `carry`, which would take the jump that lets go of a cord
	carry = "res://scripts/client/features/carry.gd",
	fish = "res://scripts/client/features/fish.gd",
	boats = "res://scripts/client/features/boats.gd",
	tablets = "res://scripts/client/features/tablets.gd",
	dye = "res://scripts/client/features/dye.gd",
	jonah = "res://scripts/client/features/jonah.gd",
	caverns = "res://scripts/client/features/caverns.gd",
	clouds = "res://scripts/client/features/clouds.gd",
	land = "res://scripts/client/features/land.gd",
	beasts = "res://scripts/client/features/beasts.gd",
	sabbath = "res://scripts/client/features/sabbath.gd",
	games = "res://scripts/client/features/games.gd",
	village = "res://scripts/client/features/village.gd",
	multitude = "res://scripts/client/features/multitude.gd",
	flood = "res://scripts/client/features/flood.gd",
	caravan = "res://scripts/client/features/caravan.gd",
	harbour = "res://scripts/client/features/harbour.gd",
	wrath = "res://scripts/client/features/wrath.gd",
	parley = "res://scripts/client/features/parley.gd",
	war = "res://scripts/client/features/war.gd",
	demands = "res://scripts/client/features/demands.gd",
	feuds = "res://scripts/client/features/feuds.gd",
	envoys = "res://scripts/client/features/envoys.gd",
	leaders = "res://scripts/client/features/leaders.gd",
	opinions = "res://scripts/client/features/opinions.gd",
	strongholds = "res://scripts/client/features/strongholds.gd",
	forts = "res://scripts/client/features/forts.gd",   # after `strongholds`, whose rows it goes by
	keep = "res://scripts/client/features/keep.gd",
	serpent = "res://scripts/client/features/serpent.gd",
	brood = "res://scripts/client/features/brood.gd",
	trophies = "res://scripts/client/features/trophies.gd",
	scrolls = "res://scripts/client/features/scrolls.gd",
	angels = "res://scripts/client/features/angels.gd",
	captains = "res://scripts/client/features/captains.gd",
	law = "res://scripts/client/features/law.gd",
	recipes = "res://scripts/client/features/recipes.gd",
	dev = "res://scripts/client/features/dev.gd",
	trowel = "res://scripts/client/features/trowel.gd",
	reach = "res://scripts/client/features/reach.gd",
	offering = "res://scripts/client/features/offering.gd",
	fertile = "res://scripts/client/features/fertile.gd",
	wings = "res://scripts/client/features/wings.gd",
	raids = "res://scripts/client/features/raids.gd",
	diggings = "res://scripts/client/features/diggings.gd",
	undo = "res://scripts/client/features/undo.gd",
	copy = "res://scripts/client/features/copy.gd",
	servants = "res://scripts/client/features/servants.gd",
	beckon = "res://scripts/client/features/beckon.gd",
	ledger = "res://scripts/client/features/ledger.gd",
	idle = "res://scripts/client/features/idle.gd",
	wonders = "res://scripts/client/features/wonders.gd",
	tidings = "res://scripts/client/features/tidings.gd",   # before `pins`: it hears first who is followed
	gestures = "res://scripts/client/features/gestures.gd",
	captions = "res://scripts/client/features/captions.gd",
	orders = "res://scripts/client/features/orders.gd",
	tasks = "res://scripts/client/features/tasks.gd",   # before `pins`: a press on the map that places a task sets no pin
	pins = "res://scripts/client/features/pins.gd",
	layers = "res://scripts/client/features/layers.gd",   # after `pins`: whose mark lies on a machine is pressed first
	recall = "res://scripts/client/features/recall.gd",
	away = "res://scripts/client/features/away.gd",
	temple = "res://scripts/client/features/temple.gd",
	tent = "res://scripts/client/features/tent.gd",
	farm = "res://scripts/client/features/farm.gd",
	years = "res://scripts/client/features/years.gd",
	seasons = "res://scripts/client/features/seasons.gd",
	flow = "res://scripts/client/features/flow.gd",
	plans = "res://scripts/client/features/plans.gd",
	damage = "res://scripts/client/features/damage.gd",
	moving = "res://scripts/client/features/moving.gd",
	switches = "res://scripts/client/features/switches.gd",
	clear = "res://scripts/client/features/clear.gd",
	alerts = "res://scripts/client/features/alerts.gd",
	prayer = "res://scripts/client/features/prayer.gd",
	visions = "res://scripts/client/features/visions.gd",
	wiki = "res://scripts/client/features/wiki.gd",
	lens = "res://scripts/client/features/lens.gd",   # last: while it is on, it hears every key before the others
	wire = "res://scripts/client/features/wire.gd",
}
var features := {}     ## id -> Feature
var hour := -1.0   ## the hour a picture is taken at, on your screen alone, see features/lens.gd. -1: the world's
var cine: Scene        ## plays the entrance scenes
var title := Net.title   ## the world of tools/trailer/still.gd. Nobody plays in it: its features show themselves, but offer nothing
var hurt := 0.0; var frame_ms := 0.0; var director = null; var post_material: ShaderMaterial; var steps := 0; var statics: Array = []   ## [model name, transform] of scenery, mirrored by the ray tracer

## Builds the world. With `soft` it takes several frames, so that the loading picture lives on and no window stands still: whoever wants that
## calls `up`. What is there by then does not run yet.
var soft := false
signal _next
func up(d: Dictionary) -> void:
	soft = true; process_mode = PROCESS_MODE_DISABLED; var one := func(): if Net.sim: _next.emit() else: Net.meanwhile(_next.emit)
	var go := func():   # under a still picture nobody sees whether a frame is late, so then as many steps go into one as there is time for
		one.call(); var end := Time.get_ticks_msec() + 30; while soft and Crossing.lies() and Time.get_ticks_msec() < end: one.call()
	get_tree().process_frame.connect(go); await setup(d); get_tree().process_frame.disconnect(go); soft = false; process_mode = PROCESS_MODE_INHERIT
## The manna of a garden before anybody took of it, laid out by the same numbers as at the host. d: as in `Sim.views.welcome`.
static func field(d: Dictionary, land: Terrain) -> SpiceField: return SpiceField.new(land, Data.reserve(d.crew, d.planet, d.stats.rules), Data.COVENANTS.get(d.get("covenant", ""), {}).get("fields", []))
func setup(d: Dictionary) -> void:
	guess.w = self; over = d.get("over", false); looks = d.get("looks", {}); _untold = true; _tell_look()
	my_id = d.you; crew = d.crew; planet = d.planet; terrain = Terrain.of(d.seed); covenant = d.get("covenant", ""); spice = field(d, terrain)
	spice.nat.load_amounts((d.amt as PackedByteArray).decompress(256 * 256 * 4, FileAccess.COMPRESSION_ZSTD).to_float32_array()); claims = d.stats.claims; st = d.stats; obj = d.obj; fac = Factory.new(self); fac.load_from(d.buildings)
	if soft: await _next
	add_child(sky); add_child(tv); tv.setup(terrain, spice)
	if soft: await _next
	add_child(figs); figs.nat.walk_on(terrain.nat)
	if soft: await _next
	fx.w = self; add_child(fx)
	if soft: await _next
	while Solid.next(): if soft: await _next
	solid = Solid.make(); player.solid = solid; builds.changed.connect(_firm)
	add_child(builds); builds.setup(fac, terrain); ents.w = self; add_child(ents); aura = Aura.new(self); add_child(aura); player.w = self; player.pos = d.pos; player.yaw = atan2(-d.pos.x, -d.pos.z)   # out from the hub, over the spice
	if d.has("view"): player.yaw = d.view[0]; player.pitch = d.view[1]   # another machine runs the world now: you never left
	_wheel = d.get("wheel", [])
	player.body_yaw = player.yaw; add_child(player)
	if soft: await _next
	_scenery()
	if soft: await _next
	add_child(garden); garden.setup(self); pool = Pool.new(self); depths = Depths.new(self); add_child(depths)
	if soft: await _next
	var cl := post_layer; cl.layer = 0; add_child(cl); post_material = ShaderMaterial.new(); post_material.shader = load("res://shaders/post.gdshader"); post.material = post_material; post.set_anchors_preset(Control.PRESET_FULL_RECT); post.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(post); post_material.set_shader_parameter("noise_t", Mats.tex("noise"))
	var iq := QuadMesh.new(); ink.shader = load("res://shaders/ink.gdshader"); ink.set_shader_parameter("noise_t", Mats.tex("noise")); ink.render_priority = -128; iq.material = ink; ink_quad.mesh = iq; ink_quad.extra_cull_margin = 16384.0; ink_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; player.cam.add_child(ink_quad); ink_quad.position.z = -1.0
	Voice.enter(self); hud = load("res://scripts/client/hud.gd").new(); hud.w = self; add_child(hud)
	if soft: await _next
	rt = RayTracing.new(); rt.w = self; add_child(rt); between = Between.new(); between.w = self; add_child(between)
	for k in FEATURES:
		add_feature(k, load(FEATURES[k]).new()); if soft: await _next
	for f: Feature in features.values(): f.hello(d.get("parts", {}).get(f.id, {}))
	if not title: cine = Scene.new(); cine.w = self; add_child(cine)
	_tell_features(); if not title: Settings.fair.connect(_fair); _fair()
	if soft: await _next
	Net.message.connect(on_message); Net.ents.connect(ents.snapshot); Net.people.connect(ents.crowd); Net.belts.connect(builds.snapshot); Net.swift.connect(_swift); Settings.changed.connect(_opts); _opts(); tv.update(player.pos, 0.0); garden.update(player.pos, 0.0, true)
	if not title: Con.w = self
	sky.clock = st.clock; sky.update(); if warms(): var q := Warm.new(); q.w = self; add_child(q)
## What you sat in when another machine took over: [id, place, yaw, height]. You sit in it again as soon as it is there.
var _wheel := []
func _back_in() -> void:
	if not ents.view.has(_wheel[0]): return
	var q := _wheel; _wheel = []; if player.vehicle or my_stat()[Rows.Crew.DEAD] > 0.0: return
	player.riding.enter(q[0], q[1], q[2]); if ents.view[q[0]].kind in Data.FLIES: player.vy = q[3]; ents.ride.take(q[1], q[2], q[3])
## Bodies meet a building where it is drawn. What stands on streams, rails and rooms has no shape.
func _firm(b: Factory.B, there: bool) -> void:
	if b.kind in Solid.NONE: return
	if there and b.data.has("xf"): b.data.firm = solid.put(b.id, b.type, b.pos, b.size, b.data.xf)
	else: solid.drop_it(b.id)
static var bare := false   ## for tools/ready.gd: does without the forts, which take a minute and are made of nothing new, and without warming up
## Does it show everything once before play starts, see Warm?
static func warms() -> bool: return not bare and DisplayServer.get_name() != "headless" or Probe.on
func add_feature(id: String, f: Feature) -> void:
	f.w = self; f.id = id; features[id] = f; add_child(f)
	if title: f.set_process_input(false); f.set_process_unhandled_input(false); f.set_process_unhandled_key_input(false)
func _exit_tree() -> void:
	if Con.w == self: Con.w = null
	if Con.w == null: Engine.time_scale = 1.0; RenderingServer.global_shader_parameter_set("strokes_lens", 1.0); RenderingServer.global_shader_parameter_set("season", Vector4.ZERO)   # else the next garden stands already and has its own
	Voice.leave(self); Sfx.leave()
	@warning_ignore("incompatible_ternary")
	if post_material: for k in ["held", "seeds_a", "seeds_b"]: post_material.set_shader_parameter(k, false if k == "held" else null)   # it may end before it was all there
	for t in daubs.tex: t.texture_rd_rid = RID()
	RenderingServer.call_on_render_thread(daubs.release)
	for c in [[Net.message, on_message], [Net.ents, ents.snapshot], [Net.people, ents.crowd], [Net.belts, builds.snapshot], [Net.swift, _swift]]: if c[0].is_connected(c[1]): c[0].disconnect(c[1])
var between: Between; var post_layer := CanvasLayer.new(); var ink := ShaderMaterial.new(); var ink_quad := MeshInstance3D.new()
var _turn := Vector2.ZERO; var _look := Vector2.ZERO
var daubs := Daubs.new()
## With the paint texture on the screen, brush marks still lie on the world and not on the glass: Daubs keeps each on its place. Where it cannot, they at least turn with the view.
func drift() -> void:
	var c := get_viewport().get_camera_3d(); if c == null: return
	var r := c.global_basis.get_euler(); var now := Vector2(r.y, r.x); _turn -= Vector2(wrapf(now.x - _look.x, -PI, PI), now.y - _look.y) / deg_to_rad(c.fov); _look = now; post_material.set_shader_parameter("drift", _turn)
	var on: bool = Settings.v.post > 0.0 and Settings.v.dabs == Settings.Paint.SCREEN; daubs.drift = _turn; daubs.clip = Vector2(c.near, c.far); daubs.layers = 2 if Settings.v.fine else 1; if on and c.compositor == null: c.compositor = Compositor.new()
	if c.compositor and on != c.compositor.compositor_effects.has(daubs):
		var l := c.compositor.compositor_effects
		if on: l.append(daubs)
		else: l.erase(daubs)
		c.compositor.compositor_effects = l
	var laid := on and daubs.ready(); if laid != (post_material.get_shader_parameter("held") == true):   # without a picture behind it a texture must not reach the shader
		daubs.again = laid; post_material.set_shader_parameter("held", laid); for i in 2: post_material.set_shader_parameter(["seeds_a", "seeds_b"][i], daubs.tex[i] if laid else null)
## Strokes on things are as large as the view at rest asks for. What widens it for a moment, speed or a blow, would otherwise change dabs all over the picture.
func lens() -> void:
	var c := get_viewport().get_camera_3d(); if c == null: return
	var now := tan(deg_to_rad(c.fov) * 0.5); var calm := tan(deg_to_rad(player.view.rest) * 0.5) if player.camera_owned and player.view.rest > 0.0 else now; sky.lens = calm
	if not is_equal_approx(calm / now, _calm): _calm = calm / now; RenderingServer.global_shader_parameter_set("strokes_lens", _calm)
var _calm := 0.0   ## as told last. 0: not yet, so that a new world does not go on with what the one before it said
func _opts() -> void:
	ink_quad.visible = Settings.v.post > 0.0; ink.set_shader_parameter("amount", Settings.v.post); ink.set_shader_parameter("wiggle", float(Settings.v.wiggle)); post.visible = Settings.v.post > 0.0; Settings.paint(post_material)

# ---------------------------------------------------------------- features
var road := []   ## the dry one through the water, as wide as it is seen: [bank, bank, metres to either side of its middle]. [] while there is none
func dry(at: Vector3) -> bool: return not road.is_empty() and Wonders.between(road[0], road[1], Vector2(at.x, at.z), road[2])
func feature(id: String) -> Feature: return features.get(id)
func _tell_features() -> void: for f: Feature in features.values(): f.state(st.get("parts", {}).get(f.id, {}))
## What a feature offers there. `by` leads the use key back to it.
func aim(o: Vector3, dir: Vector3) -> Dictionary:
	var later := {}; if title: return later   # what nobody looks at waits for a feature that says what they do look at
	for f: Feature in features.values():
		var t := f.aim(o, dir); if t.is_empty(): continue
		t.by = f.id; if not (t.has("late") and t.get("aside", false)): return t
		if later.is_empty(): later = t
	return later
## The feature that knows this key, or null.
func command(a: String) -> Feature:
	if not title: for f: Feature in features.values(): if f.command(a): return f
	return null
## The feature your hands belong to, or null.
func busy() -> Feature:
	if not title: for f: Feature in features.values(): if f.busy(): return f
	return null
## Does a feature need both your hands? Asked many times a frame.
func full() -> bool: return player.tools.armful != 0
func blow(at: Vector3, way: Vector3, most := 1) -> void:
	if not title: for f: Feature in features.values(): f.blow(at, way, most)
func of_machine(b: Factory.B) -> Control:
	var r := UI.h(16); for f: Feature in features.values(): var c := f.of_machine(b); if c: r.add_child(c)
	return r
## What the features say of the place where you are about to build, see `Feature.ghost_word`.
func ghost_word() -> String:
	var t := ""; if player.builder.path.is_empty(): return t
	var n: int = Data.BUILDINGS[player.builder.build].size; var at: Vector2 = (Vector2(player.builder.path.back()[0]) + Vector2(n, n) * 0.5) * Data.TILE
	for f: Feature in features.values(): var s := f.ghost_word(player.builder.build, at); if s: t += "   " + s
	return t
func _fair() -> void: Net.send("fair", [Settings.v.pranked])
## The mirror of Sim.may_prank for you and somebody else. Your own option counts from the moment you change it.
func may_prank(on: int) -> bool:
	var a := my_stat(); var b := stat(on); var f = feature("games"); if f and f.seeks() and hidden(on): return false   # an offer would give them away
	return st.rules.pranks and on != my_id and a.size() > Rows.Crew.FAIR and b.size() > Rows.Crew.FAIR and (Settings.v.pranked and a[Rows.Crew.FAIR] and b[Rows.Crew.FAIR] or f and f.both(on)) and a[Rows.Crew.DEAD] <= 0.0 and b[Rows.Crew.DEAD] <= 0.0
## The seventh day, and what is played on it, see features/sabbath.gd and games.gd.
func resting() -> bool: var f = feature("sabbath"); return f != null and f.rest > 0.0
func playing() -> bool: var f = feature("games"); return f != null and f.playing()
## Somebody hides, and it is not you: no name, light or mark may show where.
func hidden(id: int) -> bool: var f = feature("games"); return f != null and f.hidden(id)
## Do you decide about the rules of this world? See Sim.chief.
func chief() -> bool: var l: Array = st.get("players", []); return not l.is_empty() and l[0][Rows.Crew.PEER] == my_id

## The middle of all that is drawn finer or thicker close by. From behind that is you and not the camera: else the thick grass would end at your feet,
## the trees around you would be plain ones, and every change between your own eyes and the view from behind would plant everything anew.
func middle() -> Vector3:
	var p := player; if title or not p.camera_owned or p.puppet or p.dead or p.view.inside() or p.view.glass or p.focus.is_finite(): return cam_pos()
	var at := p.pos + Vector3.UP * 1.6; if not p.sky.on() or not p.sky.at.is_finite(): return at
	var off := Vector2(p.sky.at.x - at.x, p.sky.at.z - at.z); off = off.limit_length(maxf(off.length() - 24.0, 0.0)); return Vector3(at.x + off.x, terrain.height(at.x + off.x, at.z + off.y) + 1.6, at.z + off.y) if off else at   # it follows the free camera, but not before that is away from you
## How far it is over the ground, also from the caverns and the clouds.
func metres(at: Vector2) -> float: return Data.under_sun(player.p2()).distance_to(Data.under_sun(at))
func cam_pos() -> Vector3: return get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else player.pos
## What I made at a workshop. See Data.GEAR.
func has_gear(id: String, who := my_id) -> bool: var p := stat(who); return p.size() > Rows.Crew.NAME and id in st.get("gear", {}).get(p[Rows.Crew.NAME], []) or id in st.get("gear", {}).get("*", [])
## The mirrors of Sim.mod, Sim.economy.cost_of, Sim.economy.tech_cost, Sim.market.value and Sim.economy.can_make, and whether you can have one built.
func mod(key: String) -> float: return st.get("mods", {}).get(key, 1.0)
## What a gift of your calling is worth to you, see `Callings.worth`. What everybody has where there are no callings.
func gift(what: String) -> float: var f: Feature = features.get("callings"); return f.gift(what) if f else float(Data.GIFTS[what][1])
## What a discovery costs if it is you who learns it. `tech_cost` is the same for everybody, as on the host.
func learn_cost(id: String) -> float: return tech_cost(id) * gift("learn")
## See `Sim.economy.back`, `tech_items`, `psalm_items`.
func kept() -> float: return minf(1.0, Data.measure(st.rules, "goods"))
func back(cost: Dictionary) -> Dictionary: return Data.scaled(cost, kept())
func tech_items(id: String) -> Dictionary: return Data.tech_items(id, crew, Data.measure(st.rules, "goods"))
func offer(rank: int) -> Dictionary: return Data.offer(rank, crew, Data.measure(st.rules, "goods"))
func psalm_items(id: String, had: int) -> Dictionary: return Data.psalm_items(id, had, crew, Data.measure(st.rules, "goods"))
func build_cost(type: String) -> Dictionary: return {} if gratis else Data.scaled(Data.build_cost(type, _gifts(), covenant), mod("build_cost"))
func may_build(type: String) -> bool: return Data.knows(Data.BUILDINGS[type], st.techs) or _gifts().has(type)
## On the back of the Behemoth gifts do not count, see Village._put.
func _gifts() -> Dictionary: return {} if player and player.decked() else st.gifts
func can_make(r: String) -> bool: return Data.knows(Data.RECIPES[r], st.techs) or Data.RECIPES[r].machine in st.get("brought", []) and not Data.RECIPES[r].has("writ")
func value(item: String) -> float: return float(Data.ITEMS[item].value) * mod("price") * (mod("scales") if item == "tooth" else 1.0)
## The look of the time of year: a weight for spring, summer, autumn and winter, all zero for the garden as it always was. Who lets it
## glide calls this every frame.
var year := Vector4.ZERO; var _snow := -999.0; var _falls: Array[GPUParticles3D] = []   ## _falls: petals of spring, flakes of winter
func season_look(weights: Vector4) -> void:
	if weights == year: return
	year = weights; RenderingServer.global_shader_parameter_set("season", weights); sky.season = weights; garden.loose.season(weights); rt.season(weights)
## Petals and flakes in the air around the eye, and no snow under water, which the flood may lift.
func _year_air(c: Vector3) -> void:
	if year.w > 0.0 and _snow != garden.level: _snow = garden.level; tv.mat.set_shader_parameter("snow_level", _snow)
	var out := not player.within and not Data.below(c.x) and depths.under == 0.0
	for i in 2:
		var g := _falls[i]; var k: float = year.x if i == 0 else year.w; var on := k > 0.01 and out and not player.cab.on
		if on: g.position = c + Vector3.UP * (4.0 if i == 0 else 6.0); g.amount_ratio = k
		if on != g.emitting: g.emitting = on; if on: g.restart()
		g.visible = out
## What fat or lean years make of it, as Sim.market.season.
func season(item: String) -> float: var f = feature("years"); return f.season(item) if f else 1.0
## What a whole line costs. The first of them are gifts, as long as there are any. A stream of this kind only turns, one of another kind counts towards the price.
func line_cost(type: String, path: Array) -> Dictionary:
	if gratis: return {}
	var each := Data.scaled(Data.cost_in(type, covenant), mod("build_cost")); var free := int(st.gifts.get(type, 0)); if Data.BUILDINGS[type].kind != "belt": return Data.line_cost(type, path.slice(free), each, covenant)
	var r := {}
	for q in path.filter(func(t): var o := fac.at(t[0]); return o == null or o.type != type).slice(free): var due: Dictionary = fac.bill(type, q[0], each, covenant, kept())[0]; for k in due: r[k] = r.get(k, 0) + due[k]
	return r
var over := false                 ## you came from the garden before this one
var covenant := ""                ## what was promised for this garden, see Data.COVENANTS
## What a goal of the crew takes, see Sim.goals: goods, and talents.
func goal_items(g: Array) -> Dictionary: return tech_items(g[1]) if g[0] == "tech" else build_cost(g[1]) if g[0] == "build" else Data.ware(g[1]).cost
func goal_price(g: Array) -> float: return learn_cost(g[1]) if g[0] == "tech" else 0.0 if g[0] == "build" else ware_price(g[1])
func ware_price(k: String) -> float: return (Data.harvester_price(ents.view.values().filter(func(e): return e.kind == "harvester" and e.sub == "").size(), crew) if k == "harvester" else float(Data.ware(k).price)) * float(Data.CREWS[crew].cost)
## As Sim.market.kept_back: what the goals take of a good, and with it what somebody set.
func for_goals(item: String) -> int: return st.get("goals", []).reduce(func(n, g): return n + int(goal_items(g).get(item, 0)), 0)
func kept_back(item: String) -> int: return int(st.get("hoard", {}).get(item, 0)) + for_goals(item)
## How deep the market is for a good, as Sim.market.depth.
func depth(item: String) -> float: return float(Data.ITEMS[item].depth) * float(Data.CREWS[crew].cost) * (1.0 + Data.LEGEND_DEPTH * Data.legend(st.ext, st.reserve)) * Data.psalm(st.psalms, "plenty") * mod("market") * feature("years").deep(item)
## The price of one piece now, as Sim.market.price.
func price(item: String) -> float: return st.price.get(item, value(item) * season(item))
## What `n` of a good would bring now, as Sim.market.sell pays for them.
func sale(item: String, n: int) -> float: var d := depth(item); return price(item) * d * (1.0 - exp(-n / d))
## Seconds until the price is the full one again, 0 if it is. It recovers all the time, on the day of rest too, and what is left of a sale below half a piece is forgotten, see Sim._second.
func price_back(item: String) -> float:
	var sold := log(value(item) * season(item) / price(item)); var near := maxf(Data.MARKET_BACK, 0.5 / depth(item))
	return Data.MARKET_RECOVERY * log(sold / near) if sold > near else 0.0
func tech_cost(id: String) -> float: return 0.0 if gratis else Data.tech_cost(id, crew) * mod("research")
## What everybody looks like, by peer. Your own comes from your settings, see Look.
var looks := {}
static func mine() -> PackedByteArray: return Look.from_text(Settings.profile.look)
## You look different now. You wear it at once, the others hear of it at most twice a second, and of the last one always.
func wear(look: PackedByteArray) -> void: Settings.profile.look = Look.to_text(look); Settings.save(); ents.dress(my_id); _untold = true; _tell_look()
var _untold := false; var _told := -500
func _tell_look() -> void: var now := Net.ms(); if _untold and now - _told >= 500: _untold = false; _told = now; Net.send("look", [mine()])
func me() -> Dictionary: return ents.people.get(my_id, {})
func my_stat() -> Array: return stat(my_id)
func stat(id: int) -> Array:
	for p in st.get("players", []): if p[Rows.Crew.PEER] == id: return p
	# in the order of `Rows.Crew`
	return [my_id, "", 100.0, {}, 0.0, 0.0, 100.0, 0]
func _swift(id: String, b: PackedByteArray) -> void: if features.has(id): features[id].swift(b)
## The mirror of Sim.pack_max.
func pack_max() -> int: return Data.PACK + (Data.HELPS.ass if features.has("beasts") and features.beasts.own() == "ass" else 0)
func pack_load() -> int:
	var n := 0; var k: Dictionary = my_stat()[Rows.Crew.PACK]
	for i in k: n += k[i]
	return n
## Whether the stores have room for any of it.
func can_unload() -> bool: var k: Dictionary = my_stat()[Rows.Crew.PACK]; return k.keys().any(func(i): return k[i] > 0 and st.storage.get(i, 0) < st.cap)
## The mirror of Sim.economy.stock, and all of it.
func have(item: String) -> int: return maxi(0, st.storage.get(item, 0) + yard().get(item, 0))
func stock() -> Dictionary:
	var d: Dictionary = st.storage.duplicate(); for k in yard(): d[k] = have(k)
	return d
func yard() -> Dictionary: return features.harbour.yard if features.has("harbour") else {}
## What building one costs you: of what the crew has one of, the one that stands gives its price back, as `Sim.construction.outlay` on the host.
func outlay(type: String, cost: Dictionary) -> Dictionary:
	if not Data.BUILDINGS[type].get("one", false): return cost
	var r := cost.duplicate(); for o: Factory.B in fac.of(Data.BUILDINGS[type].kind): var had: Dictionary = back(Factory.worth(o, covenant)); for k in had: r[k] = r.get(k, 0) - had[k]
	return r
func cant_afford(cost: Dictionary, n := 1) -> String:
	if gratis: return ""
	for k in cost: if have(k) < cost[k] * n: return "Needs %d %s" % [cost[k] * n, Data.ITEMS[k].name.to_lower()]
	return ""
## The nearest good spice in a claimed field, on the side you come from.
var _spot := Vector2.INF; var _spot_t := -1e9
func spot_of_spice() -> Vector2:
	var now := Net.ms() * 0.001; if _spot.is_finite() and now - _spot_t < 1.0: return _spot
	_spot_t = now; var c := Data.erg_center(0); var a := player.p2(); if a.distance_to(c) < float(Data.ERGS[0].r): _spot = c; return c
	for i in 80: var q := a.lerp(c, i / 80.0); if spice.amount_at(q) > 0.05: _spot = q + (c - a).normalized() * 7.0; return _spot
	_spot = c; return c
## How much of the power it needs it gets, as `Factory.fed` on the host.
func fed(b: Factory.B) -> float: var l: PackedFloat32Array = st.get("shares", PackedFloat32Array()); return 0.0 if fac.rested.has(b.id) else 1.0 if l.is_empty() else maxf(0.12, l[Factory.group(b)])
## Why this machine stands still, in words. "" while it runs.
func trouble(b: Factory.B) -> String:
	var rest: String = feature("switches").rests(b); if rest == "": rest = feature("law").rests(b)
	if rest: return rest   # what else it lacks does not matter meanwhile
	var why: int = stuck.get(b.id, 0); if why > 0: return "needs %s" % Data.ITEMS[Data.KEYS[why]].name.to_lower()
	match why:
		-1: return "output is full"
		-2: return "no stream leads away"
		-3: return "nothing chosen yet"
		-5: return "no manna left in reach"
		-6: return "nothing grows on withered land"
		-7: return "rests in winter"
		-4: return "your stores keep their last %d" % Factory.keeps(b)
	return ""
## Holds a steady tremble. Unlike shake() it does not add up, however long it lasts.
func rumble(v: float) -> void: player.trauma = maxf(player.trauma, v)
func shake(v: float) -> void: player.trauma = minf(1.0, player.trauma + v)

var seams: Array[Node3D] = []
## A seam in the caverns: no moss down there, and stones in the colour they have in a pack.
func _bare(n: Node3D, c: Color) -> void:
	seams.append(n); c = c.darkened(0.6 * (1.0 - c.s))
	for m: MeshInstance3D in n.get_children(): for i in m.mesh.get_surface_count():
		if m.mesh.surface_get_material(i) == Mats.slot("stem"): m.set_surface_override_material(i, Mats.slot("cave"))
		elif m.get_surface_override_material(i): var q: ShaderMaterial = m.get_surface_override_material(i); q.set_shader_parameter("tint", c); q.set_shader_parameter("rough", 0.18); q.set_shader_parameter("dust", 0.0)
const ROCKS := 80.0   ## side of a field of rocks. Small, so that few of them reach into each shadow map and far ones are drawn plainer
func _scenery() -> void:
	# ore veins, landmarks and boulders. Boulders share three MultiMeshes per region.
	for o in terrain.ores:
		if Data.above(o.pos.x): continue   # drifts of manna, see features/clouds.gd
		var n := Mats.node("veins"); var c: Color = Data.ITEMS[o.item].color; for m in n.get_children(): for i in m.mesh.get_surface_count(): if m.mesh.surface_get_material(i) == Mats.slot("white"): var q: ShaderMaterial = Mats.slot("white").duplicate(); q.set_shader_parameter("tint", Color.from_hsv(c.h, minf(1.0, c.s * 1.5), maxf(c.v, 0.82))); q.set_shader_parameter("metallic", 0.1); q.set_shader_parameter("rough", 0.45); q.set_shader_parameter("dust", 0.25); m.set_surface_override_material(i, q)
		if Data.below(o.pos.x): _bare(n, c)
		n.position = terrain.bed_at(o.pos); n.rotation.y = o.pos.x; add_child(n); statics.append(["veins", n.transform])
	for k in ["duck", "pyramid", "box", "monkey"]: var n := Mats.node(k); n.position = terrain.bed_at(terrain.landmarks[k]); n.rotation.y = 0.7; add_child(n); statics.append([k, n.transform])
	var symbol := Label3D.new(); symbol.text = "23,426 BRICKS\n(we counted)"; symbol.font_size = 48; symbol.pixel_size = 0.004; symbol.position = terrain.bed_at(terrain.landmarks.pyramid) + Vector3(0, 0.55, 2.1); symbol.modulate = Color(0.2, 0.12, 0.06); symbol.visibility_range_end = 30.0; add_child(symbol)
	var rng := RandomNumberGenerator.new(); rng.seed = terrain.seed; var lists := {}
	for i in 5200:
		var p := Vector2(rng.randf_range(-930, 930), rng.randf_range(-930, 930)); var near := false
		if not terrain.is_rock(p.x, p.y): for a in [[9, 0], [-9, 0], [0, 9], [0, -9]]: if terrain.is_rock(p.x + a[0], p.y + a[1]): near = true
		if not near or p.length() < 60.0 and rng.randf() < 0.7: continue
		var kind := 1 + rng.randi() % 2 if rng.randf() < 0.93 else 3; var s := rng.randf_range(0.25, 1.3) * (1.0 if kind < 3 else 0.9); var key := "%d,%d,%d" % [kind, floori(p.x / ROCKS), floori(p.y / ROCKS)]
		if not lists.has(key): lists[key] = []
		lists[key].append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))).scaled(Vector3.ONE * s), terrain.bed_at(p) - Vector3.UP * 0.25 * s))
	for k in lists:
		var mi := Mats.multi(Mats.model("rock" + String(k).get_slice(",", 0))[0].mesh, lists[k].size()); for i in lists[k].size(): mi.multimesh.set_instance_transform(i, lists[k][i]); statics.append(["rock" + String(k).get_slice(",", 0), lists[k][i]]); mi.multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
		mi.multimesh.visible_instance_count = lists[k].size(); mi.visibility_range_end = 700.0; add_child(mi)
	ambient = fx.emitter("thin", 110, fx.proc(5.0, 3.2, Vector2(3, 8), Vector3(0.86, 0.02, 0.51), 9.0, Vector3(34, 0.6, 34), Vector3(0.6, 0.0, 0.3), 2.2, 0.55), 5.0); ambient.visibility_aabb = AABB(Vector3(-90, -20, -90), Vector3(180, 60, 180)); ambient.local_coords = false; add_child(ambient)
	var fall := fx.proc(11.0, 0.20, Vector2(0.3, 1.1), Vector3(0.86, -0.25, 0.51), 40.0, Vector3(15, 4, 15), Vector3(0.10, -0.16, 0.06), 1.0); fall.turbulence_enabled = true; fall.turbulence_noise_strength = 0.9; fall.turbulence_noise_scale = 5.0; fall.turbulence_influence_min = 0.05; fall.turbulence_influence_max = 0.16
	var hang := fx.proc(9.0, 0.10, Vector2(0.05, 0.35), Vector3.UP, 180.0, Vector3(13, 3, 13), Vector3(0.02, 0.01, 0.01), 1.0)
	for q in [["blossom", 90, fall, 11.0], ["mote", 60, hang, 9.0]]: var g := fx.emitter(q[0], q[1], q[2], q[3]); g.visibility_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120)); g.local_coords = false; g.preprocess = 8.0; add_child(g); drifting.append(g)
	var flake: ShaderMaterial = fx.dust_for.blossom.duplicate(); flake.set_shader_parameter("flake", 1.0)
	for q in [[260, fx.proc(9.0, 0.13, Vector2(0.3, 1.0), Vector3(0.86, -0.3, 0.51), 40.0, Vector3(16, 4, 16), Vector3(0.12, -0.20, 0.07), 1.0), 9.0, fx.dust_for.blossom], [900, fx.proc(8.0, 0.055, Vector2(0.2, 0.7), Vector3.DOWN, 40.0, Vector3(20, 6, 20), Vector3(0.05, -0.22, 0.03), 1.0), 8.0, flake]]:
		var g := fx.emitter("blossom", q[0], q[1], q[2]); g.material_override = q[3]; g.visibility_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120)); g.local_coords = false; g.preprocess = 8.0; g.emitting = false; add_child(g); _falls.append(g)

## A few petals and points of light in the air. Few on purpose: each is a speck that blinks as it turns. After a jump they start anew, as if they had always been here.
func _air(c: Vector3) -> void:
	for g in drifting:
		var to := c + Vector3.UP * (3.0 if g == drifting[0] else 0.5); var far := g.position.distance_to(to) > 25.0; g.position = to; g.emitting = not player.cab.on; g.visible = g != drifting[0] or not player.within and not Data.apart(c.x) and depths.under == 0.0 and year.w < 0.5
		if far and g.emitting: g.restart()
	_year_air(c)
func foot(p: Vector3, yaw: float, spd: float, is_soft := false) -> void:
	steps += 1; if pool.deep(p) > 0.03 or p.y < fac.water: return   # the water itself answers, see pool.gd
	var v := 0.05 if is_soft else (0.12 if spd > 5.0 else 0.10)   # your own feet are so near that all above 0.27 is equally loud, see `max_db` of the players in sfx.gd
	var g := terrain.height(p.x, p.z); if terrain.is_rock(p.x, p.z) or p.y > g + 0.2 or terrain.frozen(Vector2(p.x, p.z)): Sfx.play("step_rock", p, v); return
	tv.stamp(p, yaw, 0.13, 0.23, 0.15 if spd > 5.0 else 0.115, 0.05); fx.burst("step" if spd > 5.0 else "puff", p); Sfx.play("step_sand", p, v)

func on_message(m: String, d: Variant) -> void:
	match m:
		"state":
			var i := my_stat(); st = d; claims = d.claims; for k in st.players.size(): if st.players[k][Rows.Crew.PEER] == my_id: guess.caught_up(st.players[k][Rows.Crew.SEQ]); if i[Rows.Crew.NAME] != "": for c in range(Rows.Crew.HP, Rows.Crew.SEQ): st.players[k][c] = i[c]   # "me" is newer
			if mod("halo") <= 0.0: me()["shield_on"] = false
			_tell_features()
		"me":
			if d.is_empty() or d[Rows.Me.SEQ] < guess.mine: return   # older than what you did since
			var i := my_stat(); for k in 5: i[Rows.Crew.HP + k] = d[k]
			if d[Rows.Me.DEAD] <= 0.0: player.dead = false
		"active": builds.set_active(d)
		"stuck": stuck = {}; for i in range(0, d.size(), 2): stuck[d[i]] = d[i + 1]
		"look": looks[d[0]] = d[1]; ents.dress(d[0])
		"grown": crew = d[0]; spice.widen(d[1]); st.ext *= d[1]; st.reserve = spice.reserve; for i in st.left.size(): st.left[i] *= d[1]   # a second person plays here, see Sim.roster.grow
		"spice": spice.nat.apply_tints(d); tv.set_spice(spice)
		"badd":
			var seen := guess.confirm(d); placed(d, not seen); guess.confirmed(d)
		"bupd":
			var b: Factory.B = fac.all.get(d[Rows.Changed.ID]); if b: b.hp = d[Rows.Changed.HP]
			if b and b.data.has("asked"): if d[Rows.Changed.PEER] == my_id and d[Rows.Changed.SEQ] >= b.data.asked: b.data.erase("asked")
			if b and not b.data.has("asked"):   # else: you have changed it again since
				if b.rot != d[Rows.Changed.ROT]: fac.set_rot(b, d[Rows.Changed.ROT])
				b.recipe = d[Rows.Changed.RECIPE]; b.filter = d[Rows.Changed.FILTER]; builds.touch(b); builds.around(b.pos)
		"bdel":
			guess.lost(d[0]); gone(d[0], d[1])
		"drive": player.riding.driven(d)
		"ride": player.riding.ridden(d)
		"held": player.seating.told(d)
		"strike": blows.append(d)   # you see enemies a moment late, so the blow lands when its swing does
		"hurt": player.deeds.stop_dig(); tempo.strike(4); hurt = minf(1.0, hurt + d[0] * 0.02); shake(0.35); Sfx.play("hurt", player.pos); Pad.buzz(0.5, clampf(0.25 + d[0] * 0.02, 0.3, 1.0), 0.22)
		"died": player.fall()
		"spawn": player.dead = false; player.pos = d; player.vel = Vector3.ZERO; player.yaw = atan2(-d.x, -d.z)
		"obj": obj = d
		"ach": if not Net.title and Settings.unlock(d): hud.achievement(d)
		"fx": effect(d[0], d[1], d[2])
		_: for f: Feature in features.values(): if f.on(m, d): break
	hud.on_message(m, d)

## Puts a building into the client's world, with noise and dust unless you have seen that already.
func placed(d: Array, loud: bool) -> void:
	var piece: bool = Data.BUILDINGS[d[Rows.Built.TYPE]].kind == "shell"; var o := fac.at(d[Rows.Built.POS]) if not piece else null; if o and (o.kind == "belt" or d[Rows.Built.TYPE] == "beacon"): builds.removed(o, true)   # a belt laid over another one replaces it, a lamp its tile of track
	var b := fac.add(d[Rows.Built.TYPE], d[Rows.Built.POS], d[Rows.Built.ROT], d[Rows.Built.ID]); b.hp = d[Rows.Built.HP]; if d[Rows.Built.RECIPE] != "": fac.set_recipe(b, d[Rows.Built.RECIPE])
	if d[Rows.Built.FILTER] != "": b.filter = d[Rows.Built.FILTER]
	builds.added(b, not loud); var c := terrain.at(b.center()); if loud and c.distance_to(player.pos) < 150.0 and (not piece or randf() < 0.3): fx.burst("land" if b.size < 3 else "blast", c); Sfx.play("build", c, 0.6 + b.size * 0.1); tv.scuff(c, b.size * 2.2, 0.9)
## What was wrecked and can be raised again lies about as rubble, see the feature `damage`.
func near_ruin(p: Vector2) -> bool: var f = feature("damage"); var far := gift("mend"); return f != null and f.near(p, far if far > Data.MEND_REACH else f.NEAR)
func ruins() -> Array: var f = feature("damage"); return f.rows.values() if f else []
func gone(id: int, violent: bool, quiet := false) -> void:
	var b: Factory.B = fac.all.get(id); if b == null: return
	var c := terrain.at(b.center()); builds.removed(b); fac.remove(b); builds.around(b.pos, b.size); if quiet: return
	fx.burst("blast" if violent or b.size > 1 else "land", c); Sfx.play("explode" if violent else "unbuild", c)
	if violent: fx.burst("smoke", c); fx.flash(c + Vector3.UP * 2.0, Color(1, 0.5, 0.2), 9.0, 22.0, 0.4)

## How you stood in the last seconds: [moment of the host that was on screen, place, dodging, yaw, seconds behind the shield or -1]. The word of a blow can come after
## you have seen it fall: a lost packet is sent again a round trip later. What counts is how you stood when you saw it, or a dodge in time would be none.
const LATE := 1.5; var _stood := []
func _stand() -> void:
	var t: float = ents.beat.t; if _stood and t < _stood[-1][0]: _stood.clear()
	_stood.append([t, player.p2(), player.dodge_t > 0.0, player.yaw, player.block_t if player.blade.shields() else -1.0]); while _stood[0][0] < t - LATE: _stood.pop_front()
## How you stood when that moment of the host was on screen. null: it is still to come. []: too long ago to be held against anybody.
func stood(when: float) -> Variant:
	if _stood.is_empty() or _stood[-1][0] < when: return null
	if _stood[0][0] > when + 0.1: return []
	var i := _stood.size() - 1; while i > 0 and _stood[i - 1][0] >= when: i -= 1
	return _stood[i]
func _land() -> void:
	for d: Array in blows.duplicate(): var then: Variant = stood(d[Rows.Strike.TIME]); if then != null: blows.erase(d); if then and not Scene.running(): struck(d, then)   # who watches a scene is not hurt

## An enemy's blow reaches you. d: [damage, from, melee, who, reach, when], and from a captain his name and what he does. You decide what became of it, then tell the host. then: how you stood, if not as now.
func struck(d: Array, then := []) -> void:
	if then.is_empty(): _stand(); then = _stood[-1]
	if ward == 2 or player.idle() or player.below() or d[Rows.Strike.BY] and not ents.view.has(d[Rows.Strike.BY]) and d[Rows.Strike.REACH] > 0.0: return   # it fell before its swing landed
	if then[2] or d[Rows.Strike.REACH] > 0.0 and d[Rows.Strike.BY] and (ents.view[d[Rows.Strike.BY]].pos as Vector2 if is_same(then, _stood[-1]) else d[Rows.Strike.FROM] as Vector2).distance_to(then[1]) > d[Rows.Strike.REACH] + 1.0: return
	var how := PlayerBlade.met(d[Rows.Strike.FROM], then[1], then[3], then[4]); if d.size() > Rows.Strike.ACT: how = Captains.answer(d[Rows.Strike.NAME], d[Rows.Strike.ACT], how)   # not every blow of a captain can be held
	if how == "parry": player.blade.parried_at = ents.now   # the thrust of the sword answers it
	var n: float = d[Rows.Strike.AMOUNT]; var me_ := my_stat()
	var angel = feature("angels"); if d.size() > Rows.Strike.ACT and d[Rows.Strike.ACT] == "fire" and angel.fireproof(): return
	if how == "parry": Pad.buzz(1.0, 0.7, 0.16); tempo.strike(3); effect("parry", player.pos, 0); ents.parried(d[Rows.Strike.FROM]); n = 0.0
	elif how == "block": Pad.buzz(0.4, 0.5, 0.12); effect("block", player.pos, 0); n *= 0.25
	if n > 0.0 and me_[Rows.Crew.SHIELD] > 0.0 and (not d[Rows.Strike.MELEE] or n < 25.0): var s := minf(me_[Rows.Crew.SHIELD], n); me_[Rows.Crew.SHIELD] -= s; n -= s; effect("shield", player.pos, 0)
	if ward == 0 and how != "parry" and n >= me_[Rows.Crew.HP] and angel.spares(): return   # the blow that would fell you does not
	if n > 0.0: me_[Rows.Crew.HP] = maxf(float(ward), me_[Rows.Crew.HP] - n); on_message("hurt", [n, d[Rows.Strike.FROM]])
	# The request has `AMOUNT`, `FROM` and `MELEE` of the blow, then what became of it.
	guess.mine = Net.send("took", [d[Rows.Strike.AMOUNT], d[Rows.Strike.FROM], d[Rows.Strike.MELEE], how]); if me_[Rows.Crew.HP] <= 0.0: player.fall()

func effect(n: String, p: Vector3, x: Variant) -> void:
	match n:
		"swing": pass
		"leap": feature("arms").fx.leap(p, x); Sfx.play("dart", p)
		"swing_hit": feature("arms").struck(x); if x != my_id: ents.ring("hit", p, x)
		"hook": fx.sparks(p + Vector3.UP * 1.5, 12); Sfx.play("clang", p); feature("wrath").caught(x, p)
		"scrap": garden.shake(p, 26.0, 0.8); fx.burst("blast", p); fx.burst("fire", p + Vector3.UP * 2.0); fx.sparks(p + Vector3.UP * 2.0, 30); Sfx.play("explode", p); shake(0.3)
		"hit": garden.shake(p, 7.0, 0.35); fx.sparks(p, 12); fx.burst("ink", p); Sfx.play("hit", p); if ents.view.has(x): ents.view[x].flash = 1.0
		"death": if not ents.fallen.has(x[0]): ents.died(x[0], x[1], p, x[2]); fx.burst("shatter", p + Vector3.UP); fx.burst("soul", p + Vector3.UP * 0.9); fx.flash(p + Vector3.UP, Color(1.0, 0.78, 0.72), 3.0, 7.0, 0.5); Sfx.play("fall", p)   # the smoke goes, the garden takes its place
		"works_broken": garden.shake(p, 26.0, 0.8); fx.burst("blast", p); fx.burst("smoke", p + Vector3.UP); fx.sparks(p + Vector3.UP * 2.0, 30); Sfx.play("explode", p); shake(0.3)
		"parry": fx.sparks(p + Vector3.UP * 1.3, 30); fx.flash(p + Vector3.UP, Color(1, 0.9, 0.6), 5.0, 9.0, 0.2); Sfx.play("parry", p); shake(0.3); feature("arms").parry(p)
		"block": fx.sparks(p + Vector3.UP * 1.2, 10); Sfx.play("clang", p); ents.ring("block", p)
		"shield": fx.flash(p + Vector3.UP, Color(0.3, 0.6, 1.0), 2.5, 5.0, 0.18); Sfx.play("shield", p)
		"dart": fx.beam(p, x, Color(1.0, 0.75, 0.4), 0.015, 0.10); Sfx.play("dart", p)
		"raven": Sfx.play("raven", p + Vector3.UP, 1.3)
		"lion": Sfx.play("lion", p + Vector3.UP)
		"tracer": p = builds.fired(p, x); fx.beam(p, x, Color(1.0, 0.5, 0.2), 0.04, 0.12); fx.flash(p, Color(1, 0.6, 0.3), 4.0, 9.0, 0.10); fx.sparks(x, 8); Sfx.play("dart", p, 0.7)
		"harpoon": p = builds.fired(p, x); fx.beam(p, x, Color(1.6, 1.3, 0.9), 0.07, 0.5); Sfx.play("harpoon", p); shake(0.1)
		"smite": if x != my_id: fx.burst("puff", p + Vector3.UP); Sfx.play("smite", p + Vector3.UP)   # who flies has heard it already
		"bash": fx.burst("land", p); fx.sparks(p, 8); Sfx.play("clang", p)
		"explode": garden.shake(p, 34.0, 1.0); fx.burst("blast", p); fx.burst("fire", p + Vector3.UP); fx.flash(p + Vector3.UP * 2.0, Color(1, 0.55, 0.2), 20.0, 36.0, 0.5); Sfx.play("explode", p); shake(0.5)
		"chip": fx.sparks(p + Vector3.UP * 0.4, 6); Sfx.play("chip", p)
		"wormsign": Sfx.play("wormsign", p, 1.0)
		"emerge": garden.shake(p, 60.0, 1.0); Sfx.play("worm_roar", p, 1.2); tv.scuff(p, 26.0, 1.0)   # dust and shaking come with the breach, the bite and the fall, see EntView._up_worm
		"roar": Sfx.play("worm_roar", p, 1.0)
		"worm_death": fx.burst("worm", p); Sfx.play("worm_roar", p, 1.0)
		"eaten": fx.burst("clod", p); fx.burst("blast", p); Sfx.play("land", p, 1.3); shake(0.5)
		"carryall": Sfx.play("thopter", p, 1.0)
		"landed": garden.shake(p, 40.0, 0.7); fx.burst("blast", p); for i in 6: fx.burst("land", p + Vector3(cos(i * 1.05) * 9.0, 0.2, sin(i * 1.05) * 9.0)); shake(0.6 * (1.0 - clampf(cam_pos().distance_to(p) / 150.0, 0.0, 1.0))); Sfx.play("land", p); tv.scuff(p, 24.0, 0.6)
		"banner": feature("strongholds").fell(x)
		"scroll_jar", "treasury": feature("scrolls").burst(n, p)
		"horn": Sfx.play("horn")
		"research": Sfx.play("research")
		"gear": Sfx.play("build", p); fx.burst("land", p)
		"objective": Sfx.play("objective")
		"charter": Sfx.play("objective")
		"launch": builds.throw(Vector2(p.x, p.z)); fx.burst("land", p); Sfx.play("catapult", p)
		"light_up", "light_dust", "jars", "ladder": feature("visions").fx(n, p, x)

## All drumstakes strike together: the collar lands, sand jumps off the ground in a ring, and you feel it in your feet.
var beat := 0.0
func _drums(dt: float, c: Vector3) -> void:
	beat += dt * 0.82; if beat < 1.0: RenderingServer.global_shader_parameter_set("beat", beat); return
	beat = fmod(beat, 1.0); RenderingServer.global_shader_parameter_set("beat", beat)
	for b: Factory.B in fac.machines:
		if b.kind != "thumper" or not builds.active.has(b.id): continue
		var p := terrain.at(b.center()); var d := p.distance_to(c); if d > 260.0: continue
		Sfx.play("drum", p + Vector3.UP, 1.4); shake(0.22 * (1.0 - clampf(d / 45.0, 0.0, 1.0)))
		if d < 120.0: fx.burst("land", p); tv.scuff(p, 3.4, 0.5); tv.ripple(p, 4.2, 0.62, 0.055)

## A garden is finished and the next begins. That is a deed, and no world in which a cheat has had an effect gives one. st: of the one that ended, or of the
## one that follows it, which bears the same mark.
static func onward(state_: Dictionary) -> void:
	var d: Variant = state_.get("parts", {}).get("dev"); if d is Dictionary and d.get("cheated") == true: return
	Settings.profile.planets += 1; Settings.save(); Settings.unlock("ng_plus")
## By the console, see features/dev.gd: how fast time goes by, whether building costs nothing, and 2: nothing hurts you, 1: you are hurt but never fall.
var speed := 1.0; var gratis := false; var ward := 0
var strides := 1   ## A player never moves by more than Player.STEP at once. When time is made to run faster they take several in a picture, or the world would outrun them. At most 4: a machine that is slow as well does not get slower by it
## A host that does not manage its `host_timescale` falls behind its own word, and a guest that went by the word would run ahead of all that arrives: what moves would
## stand, then leap. So a guest goes by the stamps, by how much of the host's time comes in every two seconds, once that is clearly less. Never below 1: a host that is
## merely slow is waited for as it always was.
var pace := 1.0; var _from := -1.0; var _span := 0.0; var _paced := 1.0; var _newest := -1.0; var _still := 0.0
func _keep_pace(real: float) -> float:
	_still = 0.0 if ents.last_stamp != _newest else _still + real; _newest = ents.last_stamp
	if speed != _paced or speed <= 1.0 or ents.last_stamp < _from: _paced = speed; pace = speed; _from = ents.last_stamp; _span = 0.0; return pace
	if _still > 0.5: _from = ents.last_stamp; _span = 0.0; return pace   # silence is no pace: the line or the host waits, and what comes after it is measured anew
	_span += real; if _span < 2.0: return pace
	var seen: float = (ents.last_stamp - _from) / _span; pace = clampf(seen, 1.0, speed) if seen < speed * 0.9 else speed; _from = ents.last_stamp; _span = 0.0; return pace
var tempo := NativeTempo.new(); var slow := 1.0   ## how much slower than the world the fighters move, see tempo.rs
## Before a whirlwind: 0 to 1, how much is to be seen of it coming, and how much of a storm it is by then.
var omen := 0.0; const HERALD := 0.12
## How much is heard of the birds: by day, not when a storm comes, nor in it, nor in the rain.
func birdsong() -> float: return smoothstep(0.24, 0.30, sky.clock) * (1.0 - smoothstep(0.70, 0.76, sky.clock)) * (1.0 - minf(1.0, omen * 1.6)) * (1.0 - clampf(sky.rain * 4.0, 0.0, 1.0)) * (1.0 - clampf(sky.storm * 4.0, 0.0, 1.0)) * (1.0 - 0.6 * (features.seasons.winter() if features.has("seasons") else 0.0))
var moves := 0; var passed := 0.0   ## how often the world has moved on, and by how many seconds the last time. Not every frame does that, see Between
func _process(dt: float) -> void:
	if between: dt = between.step(dt); if dt < 0.0: return
	if _wheel: _back_in()
	_tell_look(); var t0 := Time.get_ticks_usec(); dt = minf(dt, 0.1 * maxf(1.0, speed)); moves += 1; passed = dt; var real := dt / maxf(Engine.time_scale, 0.01); var k := tempo.step(real) if Settings.v.tempo else 1.0; Probe.go()
	# Alone, the whole world holds its breath. With others in it only what you see of the fight does.
	var alone := Net.sim != null and not Net.online; if not director or director.get("a") and director.a.get("shot", "") == "duel": Engine.time_scale = (speed if Net.sim else _keep_pace(real)) * (k if alone else 1.0)
	slow = 1.0 if alone else k; post_material.set_shader_parameter("rush", tempo.heat()); strides = clampi(ceili(dt / Player.STEP), 1, 4) if speed > 1.0 else 1
	sky.clock = fmod(sky.clock + Data.day_step(sky.clock, dt, mod("day")), 1.0); var target: float = st.clock; var off := angle_difference(sky.clock * TAU, target * TAU) / TAU; sky.clock = target if absf(off) > 0.02 else fposmod(sky.clock + off * (1.0 - exp(-dt * 0.6)), 1.0)
	if hour >= 0.0: sky.clock = hour
	omen = move_toward(omen, float(st.get("omen", 0) > 0 or st.storm > 0.0), dt * 0.2); figs.turned = -2.4 * smoothstep(0.0, 1.0, omen)
	sky.storm = lerpf(sky.storm, 0.0 if Data.above(cam_pos().x) else maxf(st.storm, HERALD * omen), dt * 0.5); sky.update(); tv.storm = sky.storm; tv.clock = sky.clock
	Probe.lap("sky"); if director: director.tick(dt)
	Probe.lap("director")
	_land()
	Probe.lap("blows"); ents.update(dt); Probe.lap("ents"); for i in strides: player.tick(dt / strides)
	_stand()
	Probe.lap("player"); var c := cam_pos(); depths.update(dt, c); Probe.lap("depths"); builds.dark = 1.0 if Data.below(c.x) else sky.dark; builds.update(dt, c); _drums(dt, c); Probe.lap("builds"); figs.close = 0.0 if title or player.view.inside() or player.puppet else c.distance_to(player.pos) + 1.0; figs.update(dt * slow, c, sky.storm, real); ents.footfalls(); Probe.lap("figures"); pool.update(dt * slow, middle()); Probe.lap("water"); for f: Feature in features.values(): f.step(dt)
	Probe.lap("features"); tv.update(c, dt); Probe.lap("terrain"); garden.update(middle(), dt); Probe.lap("garden"); fx.update(dt); Probe.lap("fx"); ambient.global_position = Vector3(c.x, terrain.height(c.x, c.z) + 0.4, c.z) - get_viewport().get_camera_3d().global_basis.z * 14.0
	ambient.emitting = sky.storm > 0.02 and not player.within and not Data.apart(c.x) and depths.under == 0.0; ambient.amount_ratio = clampf(sky.storm, 0.05, 1.0); _air(c); hurt = maxf(0.0, hurt - dt * 0.8); post_material.set_shader_parameter("hurt", maxf(hurt, 0.55 * (1.0 - my_stat()[Rows.Crew.HP] / 100.0) - 0.25)); post_material.set_shader_parameter("veil", sky.storm * 0.35); drift(); lens()
	if not title: Sfx.scene(self, dt)
	Probe.lap("sound"); frame_ms = lerpf(frame_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)
