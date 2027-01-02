extends "res://staging/scene.gd"
## Buildings as they stand: every kind at work, its tiers, the Tower of Babel and the stations.

static func serves() -> Dictionary:
	var l := {}
	l["works"] = {play = "_works", played = true}
	l["tiers"] = {play = "_tiers", played = true, early = "_tiers_stage"}
	l["tower"] = {play = "_tower", played = true}
	for n: String in STATION:
		l[n] = {still = "_station_still", place = "_station_place", staged = "_stations_staged", hub = false, clock = STATION[n][0]}
	return l

static func _tiers_stage(s: Sim, _o: Dictionary) -> void:
	tiered = Stage.tiers(s)

static func _stations_staged(s: Sim, o: Dictionary) -> void:
	_stations(s, o.shot)

func _station_still() -> void:
	var p := w.player
	for b: Factory.B in w.fac.machines: if b.kind == "station": b.data.life = 1.0   # somebody has been at work for a while
	if STATION[a.shot].size() > 6: w.hud.open(STATION[a.shot][6])
	p.pos = _at_station(STATION[a.shot][4]); var at: Vector2 = w.fac.station(STATION[a.shot][1], Vector2.ZERO).center() - p.p2(); p.body_yaw = atan2(-at.x, -at.y); p.yaw = p.body_yaw

func _station_place() -> void:
	var q: Array = STATION[a.shot]; cam.fov = q[5]; cam.look_at_from_position(_at_station(q[2]), _at_station(q[3]))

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
