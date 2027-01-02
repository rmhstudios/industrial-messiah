extends Feature
## The games of the day of rest: the window that calls them, what they put into the garden, and who wears a wreath. The rules are in
## scripts/sim/parts/games.gd. When you pass a gate, are hit or find somebody your own machine decides, and shows it in that frame.

const G := Data.GAMES; const ORDER := ["race", "derby", "hide", "contest"]
const Seen := preload("res://scripts/client/features/raids.gd")   # the banner of a camp, and how many of them are drawn at once
const CALLS := {race = "a serpent race", derby = "a harvester derby", hide = "hide and seek", contest = "the contest of houses"}
const HOW := {race = "Eight gates round the plateau. The first through the last one wins.", derby = "Stay in the ring while it shrinks. A lowered drum is slow and heavy.", hide = "One seeks, all others hide near the cottage. Two or more.", contest = "Bring their banner home three times. Blades count. Two or more."}
const REEDS := 64; const RING := 10; const SINKS := 0.3; const TALL := 2.2; const SOON := 0.5; const HOLD := 1.0; const TUNE := [0, 2, 4, 5, 7, 9, 11, 12]   ## SOON: seconds until the host is told again. TUNE: steps of a scale, one per gate
var now := {}             ## {id, phase, left, spot, seeker, who} as the host told it last, {}: none
var best := {}            ## name -> seconds for the race
var wreaths := []         ## names
var worn: Crowns
var _clock := 0.0; var _tell := 0.0; var _asked := 0; var _score := 0; var _seated := 0   ## _tell: when the host hears it again. _asked: how often it said no to that. _score: gates it had counted a moment ago. _seated: in which serpent you already look ahead
var _t := 0.0; var _times: Array[float] = []; var _cut: Array[float] = []; var _was := Vector2.INF; var _near := false   ## the race as your machine knows it: seconds, those at each gate, those the host said no to
var _over := 0.0; var _seen := {}; var _hit := {}                                 ## the derby: seconds you are out of the ring, id -> [place, speed] of the others, id -> when it may jolt you again
var _got := {}; var _sure := {}; var _look := 0.0; var _far := false              ## the seeker: peer -> when you found them, until the host knows it too, whom you were told you found, seconds somebody is in full view
var _took := -1.0; var _brought := -1.0; var _barred := 0.0   ## the contest as your machine knows it: when you took the banner or brought it home, until the host has said so, and from when you may try again after its no
var _flags := []; var _friends := []                               ## the two banners, and the small ones on the backs of those of each side
var _want := ""; var _until := 0.0; var _left := 0.0                              ## the game you asked for, and until when that counts though the host has not said so. _left: the same for leaving
var _gates := []; var _lamp := []; var _reeds := []; var _at := PackedVector2Array(); var _grown := 0.0; var _next := -1; var _r := 0.0; var _from := 0.0; var _walk := 9.0
var _plate := UI.tag(Vector4(24, 8, 24, 9)); var _score_ := UI.h(8); var _us := UI.label("", UI.GREAT, UI.BONE, "num", 600); var _them := UI.label("", UI.GREAT, UI.BONE, "num", 600); var _a := UI.label("", UI.GREAT, UI.BONE, "num", 600); var _b := UI.label("", UI.GREAT, UI.AMBER, "num", 600); var _count := UI.glow(UI.label("", 100, UI.AMBER, "num", 600)); var _said := 0   # sign: counts down across the picture
var _dark := ColorRect.new(); var _dark_n := UI.label("", 90, UI.AMBER, "num", 500); var _eye := Control.new()   # sign: counts in the dark
var _leave := UI.tag(Vector4(10, 6, 18, 7)); var _ring := UI.use_ring(50.0); var _held := false; var _hold := 0.0; var _linger := 0.0

# ---------------------------------------------------------------- who asks from outside
func _mine() -> Array:
	for q: Array in now.get("who", []): if q[0] == w.my_id: return q
	return []
func playing() -> bool: return now.get("phase", "") in ["set", "run"] and not _mine().is_empty()
## Your side in the contest, -1 when you are not in it.
func _side() -> int: return _mine()[1] if playing() and now.id == "contest" else -1
## Who carries the banner of that side by what your machine knows, 0: it stands at its base.
func _bearer(k: int) -> int:
	var s := _side()
	if s >= 0 and k != s and (_took >= 0.0 or now.bear[k] == w.my_id): return 0 if _brought >= 0.0 else w.my_id
	return now.bear[k]
## Where the banner of that side is.
func _banner_at(k: int) -> Vector2:
	var c := _bearer(k); if c == w.my_id and c: return w.player.p2()
	var a: Dictionary = w.ents.people.get(c, {}); return Vector2(a.at.x, a.at.z) if c and a.has("at") else now.bases[k]
func _house(k: int) -> Color: return Hues.house(now.houses[k]).lightened(0.35)
## Everybody waits for the start, except those who look for a place to hide.
func still() -> bool: return now.get("phase", "") == "set" and now.id != "hide" and playing()
## They hide, and it is not yourself: nothing may tell where they are.
func hidden(who: int) -> bool: return now.get("id", "") == "hide" and now.phase in ["set", "run"] and who != w.my_id and not who in now.seeker and not _got.has(who) and now.who.any(func(q): return q[0] == who)
## You and somebody else are in it of your own will, so what you do to each other is fair. The mirror of Games.both.
func both(who: int) -> bool: return playing() and now.who.any(func(q): return q[0] == who)
## May you strike them with a blade? The mirror of Games.foes.
func foes(q: int) -> bool:
	if now.get("id", "") != "contest" or now.phase != "run" or not playing(): return false
	return now.who.any(func(o): return o[0] == q and o[1] != _mine()[1])
func seeks() -> bool: return playing() and w.my_id in now.seeker
## Where to, instead of the next step of the guide.
func goal() -> Array:
	var s := _side()
	if s >= 0: return ([now.bases[s], "Home", 4.0] if _bearer(1 - s) == w.my_id else [_banner_at(1 - s), "Banner", 4.0]) if now.phase == "run" else []
	return [_at[_times.size()], "Gate", 6.0] if playing() and now.id == "race" and _times.size() < _at.size() else []
## Did this step go past within the width of a gate? A long one may jump over it.
static func gate_passed(from: Vector2, to: Vector2, at: Vector2) -> bool: return Geometry2D.get_closest_point_to_segment(at, from, to).distance_to(at) <= G.race.wide
@warning_ignore("integer_division")
static func tenths(t: float) -> String: return "%d:%04.1f" % [int(t) / 60, floorf(fmod(t, 60.0) * 10.0) / 10.0]

# ---------------------------------------------------------------- what is there from the start
func _ready() -> void:
	for k in 2:
		_flags.append(Seen.Many.new("flag%d" % k, Seen.banner(), 1)); _friends.append(Seen.Many.new("side%d" % k, Seen.banner(), Data.MAX_PLAYERS)); add_child(_flags[k]); add_child(_friends[k])
	worn = Crowns.new(w, "wreath"); add_child(worn); _gates = _many("gate", G.race.gates, "body"); _lamp = _many("gate", 1, "light", 7.0); _reeds = _many("pennon", REEDS)
	var h := UI.h(22); _plate.add_child(h); h.add_child(_a); h.add_child(_score_); _score_.add_child(_us); _score_.add_child(UI.label(":", UI.GREAT, UI.DIM, "num", 600)); _score_.add_child(_them); h.add_child(_b); w.hud.anchor(_plate, 0.5, 0, Vector2(0, 160), Vector2.ZERO); _plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	w.hud.outline(_count); w.hud.anchor(_count, 0.5, 0.58, Vector2.ZERO, Vector2.ZERO); _count.grow_horizontal = Control.GROW_DIRECTION_BOTH; _count.grow_vertical = Control.GROW_DIRECTION_BOTH
	_dark.color = UI.INK; _dark.set_anchors_preset(Control.PRESET_FULL_RECT); var v := UI.v(10); v.set_anchors_preset(Control.PRESET_FULL_RECT); v.alignment = BoxContainer.ALIGNMENT_CENTER; _dark.add_child(v); w.hud.root.add_child(_dark)
	var t := UI.title(G.hide.name, 62); for l: Label in [t, _dark_n]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)   # sign
	_eye.set_anchors_preset(Control.PRESET_FULL_RECT); _eye.mouse_filter = Control.MOUSE_FILTER_IGNORE; w.hud.main.add_child(_eye); _eye.draw.connect(func(): _eye.draw_arc(_eye.size * 0.5, lerpf(34.0, 13.0, _look / G.hide.look), 0, TAU, 48, UI.SPICE, 2.0, true))
	var r := UI.h(10); _leave.add_child(r); r.add_child(_ring); r.add_child(UI.label("Hold to leave", UI.TEXT, UI.BONE, "body", 500))
	w.hud.anchor(_leave, 0.5, 0.5, Vector2(0, 84), Vector2.ZERO); _leave.grow_horizontal = Control.GROW_DIRECTION_BOTH
	for c: Control in [_plate, _count, _dark, _eye, _leave]: c.visible = false; c.mouse_filter = Control.MOUSE_FILTER_IGNORE
## One MultiMesh per surface of a model: [[MultiMesh, where the part sits in the model]].
func _many(model: String, n: int, part := "", glow := 0.0) -> Array:   # `glow`: brighter than the lanterns it shares its material with
	var r := []
	for q in Mats.model(model):
		if part and q.name != part: continue
		var m := Mats.multi(q.mesh, n); m.custom_aabb = AABB(Vector3(-1100, -60, -1100), Vector3(2200, 400, 2200)); add_child(m); r.append([m.multimesh, q.xf])
		if glow: var mat: ShaderMaterial = q.mesh.surface_get_material(0).duplicate(); mat.set_shader_parameter("glow_power", glow); m.material_override = mat
		for i in n: m.multimesh.set_instance_custom_data(i, Color(1, fmod(i * 0.37, 1.0), 0, 0))
	return r
static func _put(l: Array, i: int, x: Transform3D) -> void: for q in l: q[0].set_instance_transform(i, x * (q[1] as Transform3D))
static func _show(l: Array, n: int) -> void: for q in l: q[0].visible_instance_count = n

# ---------------------------------------------------------------- what the host says
func hello(d: Dictionary) -> void: best = d.get("best", {}); _take(d.get("game", {}), true)
func state(d: Dictionary) -> void:
	wreaths = d.get("wreaths", []); worn.wear(w.st.get("players", []).filter(func(p): return p[Rows.Crew.NAME] in wreaths).map(func(p): return p[Rows.Crew.PEER]))
	if w.hud.win and w.hud.tab == "games" and (not w.resting() or playing()): w.hud.close()
func on(m: String, d: Variant) -> bool:
	match m:
		"game": _take(d[0])
		"game_end": _end(d[0], d[1], d[2])
		"gate_no": if _mine() and d[0] == _mine()[1] and _clock >= _no: _no = _clock + SOON * 0.6; _asked += 1   # what piled up on the line counts once
		_: return false
	return true
func _name(who: int) -> String: return w.stat(who)[Rows.Crew.NAME]
func _take(d: Dictionary, first := false) -> void:
	var was := now; now = d.duplicate(true); var phase: String = now.get("phase", ""); var new: bool = phase != was.get("phase", "") or now.get("id", "") != was.get("id", "")   # on the host its lists go on changing
	if new and phase in ["", "set"]: _took = -1.0; _brought = -1.0; _barred = 0.0; _times.clear(); _cut.clear(); _sure.clear(); _no = 0.0; _t = 0.0; _was = Vector2.INF; _near = false; _over = 0.0; _seen.clear(); _hit.clear(); _got.clear(); _look = 0.0; _far = false; _asked = 0; _score = 0; _seated = 0; _said = 0; _held = false; _linger = 0.0
	if new and phase in ["", "set"] or first: _lay()
	if first or phase == "": _redraw()
	elif new:
		_redraw(); var caller: int = now.who[0][0] if now.who else 0
		if phase == "call" and caller != w.my_id: w.hud.toast("%s calls %s: {games}" % [_name(caller), CALLS[now.id]], "note")
		elif phase == "set" and playing() and w.hud.win and w.hud.tab == "games": w.hud.close()
		elif phase == "run" and playing(): Sfx.play("gate", null, 1.0, 0.5)
		if phase == "set" and now.id == "hide" and playing() and not seeks(): w.hud.toast("%s seeks" % _name(now.seeker[0]), "note")
	else:
		if phase == "call": _redraw()
		if now.id == "contest" and phase == "run": _flag_news(was)
		if now.id == "hide" and playing(): for who: int in now.seeker: if not who in was.seeker: _told_found(who)
		if now.id == "derby": for q: Array in now.who: if q[2] and was.who.any(func(o): return o[0] == q[0] and not o[2]): w.hud.toast("You are out" if q[0] == w.my_id else "%s is out" % _name(q[0]), "bad" if q[0] == w.my_id else "note")
## Who took a banner and who brought one, and whether the host agrees with what your machine showed long ago.
func _flag_news(was: Dictionary) -> void:
	var s := _side()
	for k in 2:
		var q: int = now.bear[k]; if q and q != was.bear[k] and q != w.my_id: _said_took(q, k)
		if now.points[k] > was.points[k] and was.bear[1 - k] and was.bear[1 - k] != w.my_id: w.hud.toast("%s brought the banner home" % _name(was.bear[1 - k]), "good" if k == s else "bad")
	if s < 0: return
	if _brought >= 0.0 and now.points[s] > was.points[s]: _brought = -1.0; _took = -1.0
	if now.bear[1 - s] == w.my_id: _took = -1.0
	elif now.bear[1 - s] or was.bear[1 - s] == w.my_id: _took = -1.0; _brought = -1.0
func _said_took(q: int, k: int) -> void: w.hud.toast("%s took the banner of the %s" % ["You" if q == w.my_id else _name(q), Data.HOUSES[now.houses[k]].name], "good" if _side() >= 0 and k != _side() else "bad")
func _told_found(who: int) -> void:
	_got.erase(who); if _sure.has(who): return   # your own find, said long ago
	w.hud.toast("You are found" if who == w.my_id else "%s is found" % _name(who), "bad" if who == w.my_id else "note")
func _end(g: String, names: Array, t: float) -> void:
	if g == "race" and names and t > 0.0: best[names[0]] = minf(t, best.get(names[0], INF))
	if g == "race" and _home > 0.0: var me: String = w.my_stat()[Rows.Crew.NAME]; best[me] = minf(_home, best.get(me, INF))   # yours counts whoever won
	var who: String = ", ".join(names) if names.size() < 4 else "%s, %s and %d more" % [names[0], names[1], names.size() - 2]
	if names: w.hud.big(who, G[g].name + ("   " + tenths(t) if t > 0.0 else ""), UI.SPICE_PEN, 5.0, false, "crown")
	elif g == "race" and _home > 0.0: w.hud.big(tenths(_home), G[g].name, UI.BONE, 4.0)   # alone, and slower than before
	_home = 0.0
var _no := 0.0            ## when another no of the host counts
var _home := 0.0          ## your own time once you are through the last gate, until the end is told

# ---------------------------------------------------------------- the window
func page() -> Array: return ["games", "Games"] if w.resting() else []
func page_size() -> Vector2: return Vector2(804, 420)
func command(a: String) -> bool:
	if a == "games" and w.resting() and not playing(): w.hud.toggle("games"); return true
	return false
func tip() -> String: return "{games} games" if w.resting() and not playing() else ""
func _redraw() -> void: if w.hud.win and w.hud.tab == "games": w.hud.rebuild.call_deferred()
func draw_page(c: Control) -> void:
	var hud = w.hud; var left := UI.label("", UI.LEAD, UI.STAMP, "num", 600); hud.header(c, "Games", left); hud.live.append(func(): left.text = UI.clock(w.feature("sabbath").rest)); c.add_theme_constant_override("separation", 4)   # four of them, also on a small picture
	for g: String in ORDER:
		var p := UI.card(6); var r := UI.h(16); p.add_child(r); var v := UI.v(0); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r.add_child(v); var n := UI.h(14); v.add_child(n); n.add_child(UI.label(G[g].name, UI.LEAD, UI.BONE, "body", 600))
		var mine: float = best.get(w.my_stat()[Rows.Crew.NAME], 0.0) if g == "race" else 0.0; if mine > 0.0: var b := UI.label("Your best " + tenths(mine), UI.NOTE, UI.AMBER, "body", 600); b.size_flags_vertical = Control.SIZE_SHRINK_END; n.add_child(b)
		v.add_child(UI.wrap(UI.label(HOW[g], UI.NOTE, UI.DIM), 560)); var q := UI.button("Call", _ask.bind(g)); q.custom_minimum_size = Vector2(130, 38); q.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(q); c.add_child(p); hud.live.append(_label.bind(q, g)); _label(q, g)
	var f := UI.h(16); c.add_child(f); if w.st.rules.pranks: f.add_child(UI.wrap(UI.label("Pranks are always allowed in games.", UI.NOTE, UI.DIM), 480))
	f.add_child(UI.gap()); var on_ := UI.button("Work on", func(): Net.send("work_on"); hud.close()); f.add_child(on_); var late := func(): on_.disabled = w.feature("sabbath").rest <= Data.SABBATH.late
	hud.live.append(late); late.call()
func _label(q: Button, g: String) -> void:
	var called: bool = now.get("id", "") == g and now.phase == "call"; var mine := not _mine().is_empty() or _want == g and _clock < _until   # yours shows at once
	called = called or now.is_empty() and mine; q.text = "Joined" if called and mine else ("Join   %d" % ceilf(now.left) if called else "Call"); q.disabled = w.player.idle() or not called and (not now.is_empty() or w.feature("sabbath").rest <= G.call or w.st.players.size() < G[g].get("least", 1) or g == "contest" and not w.st.rules.blades) or called and mine
func _ask(g: String) -> void: _want = g; _until = _clock + 1.5; var join: bool = now.get("phase", "") == "call"; Net.send("game_join" if join else "game_call", [] if join else [g]); w.hud.run_live()

# ---------------------------------------------------------------- the banners
## Each stands at its base, or upright on the back of whoever carries it. All others of the contest wear a small one of their house.
func _banners() -> void:
	var small := [[], []]; var carried := [_bearer(0), _bearer(1)]
	for k in 2:
		var x: Variant
		if carried[k] == 0: var way: Vector2 = (now.spot as Vector2) - now.bases[k]; x = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.y)), w.terrain.at(now.bases[k]))
		else: x = _on(carried[k], Seen.POLE)
		_flags[k].show_([x] if x != null else [], now.houses[k])
	for q: Array in now.who:
		if q[0] == w.my_id or q[0] in carried: continue
		var x: Variant = _on(q[0], Seen.PENNON); if x != null: small[q[1]].append(x)
	for k in 2: _friends[k].show_(small[k], now.houses[k])
## On somebody's back, or null when it cannot be seen there: they are gone, or it is you and the camera is in your head.
func _on(who: int, k: float) -> Variant:
	var at: Vector3; var yaw: float
	if who == w.my_id:
		if w.player.view.inside(): return null
		at = w.player.pos; yaw = w.player.yaw
	else:
		var a: Dictionary = w.ents.people.get(who, {}); if not a.has("at") or a.dead: return null
		at = a.at; yaw = a.yaw
	var b := Basis(Vector3.UP, yaw); return Transform3D(b * Basis(Vector3.RIGHT, 0.08) * Basis.from_scale(Vector3.ONE * k), at + b * (Seen.BACK + Vector3.UP * (Seen.POLE - k) * 2.4))

# ---------------------------------------------------------------- gates and ring
## Everything that stands there while this game lasts, or nothing.
func _lay() -> void:
	var on_: bool = now.get("phase", "") in ["set", "run"]; var race: bool = on_ and now.id == "race"; _at = Games.gates(w.terrain) if race else PackedVector2Array(); _grown = 0.0; _next = -1; _walk = 9.0
	_show(_gates, 0); _show(_lamp, 0); _show(_reeds, 0); for m in _flags + _friends: m.show_([], 0)
	if not on_ or race: return
	if now.id == "contest":   # a small ring round each base, where a banner counts as brought home
		@warning_ignore("integer_division")
		for i in RING * 2: var q: Vector2 = now.bases[i % 2] + Vector2.from_angle(i / 2 * TAU / RING) * G.contest.home; _put(_reeds, i, Transform3D(Basis(Vector3.UP, i * 0.4).scaled(Vector3.ONE * 0.4), w.terrain.at(q)))
		_show(_reeds, RING * 2); return
	_r = _wide(); _from = _r; _stand(1.0); _show(_reeds, REEDS)
## Metres from the middle to the reeds.
func _wide() -> float: return G.hide.area if now.id == "hide" else (Games.ring(G.derby.most - now.left) if now.phase == "run" else float(G.derby.from))
## Across the way from the last one to the next, each foot on its own ground.
func _gate_at(i: int, k: float) -> Transform3D:
	var n := _at.size(); var way := (_at[(i + 1) % n] - _at[(i + n - 1) % n]).normalized(); var x := way.orthogonal() * 8.0; var a := w.terrain.at(_at[i] - x); var b := w.terrain.at(_at[i] + x)
	var r := (b - a).normalized(); var z := r.cross(Vector3.UP).normalized(); return Transform3D(Basis(r, z.cross(r), z) * Basis.from_scale(Vector3(1, k, 1)), (a + b) * 0.5)
## The reeds of a ring that got smaller sink a little, go a step further in and rise, one after the other, as if they walked.
func _stand(t: float) -> void:
	var tall: float = TALL if now.id == "derby" else 1.0   # over the grass and the harvesters, from the other side of the ring
	for i in REEDS:
		var k := clampf(t * 1.6 - 0.6 * float(i % 8) / 8.0, 0.0, 1.0); var a := i * TAU / REEDS; var p := w.terrain.at((now.spot as Vector2) + Vector2.from_angle(a) * lerpf(_from, _r, smoothstep(0.0, 1.0, k))); p.y -= SINKS * tall * (1.0 - absf(k * 2.0 - 1.0)); _put(_reeds, i, Transform3D(Basis(Vector3.UP, i * 0.05).scaled(Vector3.ONE * tall), p))
func _garden(dt: float) -> void:
	if now.id == "contest": _banners(); return
	if now.id == "race":
		if _grown < 1.0: _grown = minf(1.0, _grown + dt * 1.2); _show(_gates, _at.size()); for i in _at.size(): _put(_gates, i, _gate_at(i, maxf(0.02, 1.0 - pow(1.0 - _grown, 3.0))))
		var n: int = _times.size() if playing() and _grown >= 1.0 and _times.size() < _at.size() else -1
		if n != _next: _next = n; _show(_lamp, int(n >= 0)); if n >= 0: _put(_lamp, 0, _gate_at(n, 1.0))
		return
	var r := _wide(); if absf(r - _r) > 1.0 and _walk >= 1.0: _from = _r; _r = r; _walk = 0.0
	if _walk < 1.0: _walk = minf(1.0, _walk + dt * 1.8); _stand(_walk)
## A banner of the contest on a map, larger while it has to show a pattern.
func _contest_mark(c: Control, q: Vector2, k: int) -> void:
	if not Hues.signs: c.draw_circle(q, 5.5, UI.INK, true, -1, true); c.draw_circle(q, 4.0, _house(k), true, -1, true); return
	c.draw_rect(Rect2(q - Vector2(7, 7), Vector2(14, 14)), UI.INK); Hues.fill(c, Hues.square(q, 5.5), now.houses[k], _house(k))
## On the radar and on the large map. `at` says where a place lies there, or INF when it does not.
func map(c: Control, at: Callable) -> void:
	if not now.get("phase", "") in ["set", "run"]: return
	for i in _at.size(): var q: Vector2 = at.call(_at[i]); if q.is_finite(): var on_: bool = i == _next; c.draw_circle(q, 5.5 if on_ else 4.0, UI.INK, true, -1, true); c.draw_arc(q, 4.0 if on_ else 2.8, 0, TAU, 20, UI.SPICE if on_ or i > _next else UI.DIM, 2.0, true)
	if now.id == "contest":
		for k in 2: var q: Vector2 = at.call(_banner_at(k)); if q.is_finite(): _contest_mark(c, q, k)
		return
	if now.id == "race": return
	var last := Vector2.INF
	for i in 49:
		var q: Vector2 = at.call((now.spot as Vector2) + Vector2.from_angle(i * TAU / 48.0) * _wide()); if q.is_finite() and last.is_finite(): c.draw_line(last, q, UI.SPICE, 1.8, true)
		last = q

# ---------------------------------------------------------------- every frame
func step(dt: float) -> void:
	if _shown: return
	_clock += dt; worn.step(); if now: now.left = maxf(0.0, now.left - dt)
	var on_: bool = now.get("phase", "") in ["set", "run"]; if on_: _garden(dt)
	var in_: bool = on_ and playing(); if in_:
		_face()
		if now.phase == "run": call("_run_" + String(now.id), dt)
	in_ = in_ and playing(); _draw(in_); _go(in_, dt)   # it may have ended just now
## The game has put you there, looking the way it goes. The host may say so before it shows the animal.
func _face() -> void:
	if now.id == "contest" and now.phase == "set" and _seated == 0:   # everybody looks to the middle once, from where they were put
		var to: Vector2 = (now.spot as Vector2) - w.player.p2(); if to.length() < G.contest.apart * 0.5 + 6.0: _seated = 1; w.player.yaw = atan2(-to.x, -to.y); w.player.pitch = -0.05
	var p := w.player; var e: Dictionary = w.ents.view.get(p.worm, {}); if now.id == "race" and e and _seated != p.worm: _seated = p.worm; p.yaw = e.yaw; p.pitch = -0.12; p.vyaw = e.yaw; p.vpos = e.pos
func _run_race(dt: float) -> void:
	var p := w.player; _t += dt; var score: int = _mine()[1]; while _times.size() < score: _times.append(_cut[_times.size()] if _times.size() < _cut.size() else _t); _near = false   # counted after all: never behind the host
	if score != _score: _score = score; _asked = 0; _tell = 0.0   # and the next one at once: after a dead line there may be several to tell
	var n := _times.size()
	if p.worm and w.ents.view.has(p.worm):
		var at := p.vpos; if _was.is_finite() and n < _at.size():
			if gate_passed(_was, at, _at[n]): _near = true
			if _near and (at.distance_to(_at[n]) > _was.distance_to(_at[n]) or at.distance_to(_at[n]) < 2.0): _through(n)   # where you are nearest to its middle
		_was = at
	if _times.size() <= score: _asked = 0; return
	if _asked > 5: _cut = _times.duplicate(); _times.resize(score); _asked = 0; _home = 0.0; _near = false; _was = Vector2.INF; return   # the host has said no for 3 s, silence is not enough: once more through that one
	if _clock < _tell: return
	_tell = _clock + SOON; Net.send("gate", [score, _times[score]])
func _through(n: int) -> void:
	_times.append(_t); _near = false; _tell = 0.0; _asked = 0; if n == G.race.gates - 1: _home = _t
	var at := w.terrain.at(_at[n]) + Vector3.UP * 7.0; Sfx.play("gate", null, 1.0, pow(2.0, TUNE[n] / 12.0)); w.fx.flash(at, Color(1.0, 0.82, 0.45), 8.0, 26.0, 0.5); w.fx.burst("petals", at); Pad.buzz(0.3, 0.4, 0.15)

func _run_derby(dt: float) -> void:
	var p := w.player; var e: Dictionary = w.ents.view.get(p.vehicle, {}); if _mine()[2] or e.is_empty(): return
	_over = _over + dt if p.vpos.distance_to(now.spot) > Games.ring(G.derby.most - now.left) + 1.0 else 0.0; if _over > 0.5 and _clock >= _tell: _tell = _clock + SOON; Net.send("derby_out")
	for o in w.ents.view.values():
		if o.sub != "lent": continue
		var q: Array = _seen.get(o.id, [o.pos, Vector2.ZERO]); q[1] = (q[1] as Vector2).lerp((((o.pos as Vector2) - q[0]) / maxf(dt, 0.001)).limit_length(16.0), 1.0 - exp(-dt * 14.0)); q[0] = o.pos; _seen[o.id] = q
	for o in w.ents.view.values(): if o.sub == "lent" and o.id != e.id and p.vpos.distance_to(o.pos) < G.derby.reach: _bump(e, o, dt)
## Yours alone: the other's machine throws the other back.
func _bump(e: Dictionary, o: Dictionary, dt: float) -> void:
	var p := w.player; var va: Vector2 = _seen[e.id][1]; var vb: Vector2 = _seen[o.id][1]; var n := (p.vpos - (o.pos as Vector2)).normalized(); var hard: float = (vb - va).dot(n)
	if hard < 0.8 or _clock < _hit.get(o.id, 0.0): w.ents.ride.shove(n * (G.derby.reach - p.vpos.distance_to(o.pos)) * 20.0 * dt, 0.1); return   # side by side they only push
	_hit[o.id] = _clock + 0.35; var by := Games.bump(p.vpos, o.pos, va, vb, G.derby.heavy if p.dig else 1.0, G.derby.heavy if o.flag else 1.0); w.ents.ride.shove(by.limit_length(16.0), G.derby.loose); _seen[e.id][1] = va + by
	var at := w.terrain.at(p.vpos.lerp(o.pos, 0.5)) + Vector3.UP * 1.4; w.shake(clampf(hard / 12.0, 0.25, 0.5)); Sfx.play("bump", at, clampf(hard / 9.0, 0.4, 1.2)); w.fx.burst("land", at); w.fx.sparks(at, 8); Pad.buzz(0.6, 0.6, 0.18)

## Your machine says that you took the banner or brought it, shows it at once, and says so until the host agrees. After 3 s of no it gives up.
func _run_contest(_dt: float) -> void:
	var p := w.player; var s: int = _mine()[1]; var o := 1 - s
	if p.vehicle or p.worm or p.on or p.dead or p.bound: _took = -1.0; _brought = -1.0; return
	var at := p.p2(); var mine: bool = _bearer(o) == w.my_id or _brought >= 0.0
	if _brought < 0.0 and not mine:
		if now.bear[o] == 0 and _clock >= _barred and at.distance_to(now.bases[o]) <= G.contest.take:
			_took = _clock; _tell = _clock + SOON; _said_took(w.my_id, o); _mark_at(now.bases[o]); Net.send("flag_take", [0.0])
		return
	if _brought < 0.0 and at.distance_to(now.bases[s]) <= G.contest.home:
		_brought = _clock; _tell = _clock + SOON; _mark_at(now.bases[s]); w.hud.toast("You brought the banner home", "good"); Net.send("flag_home", [0.0]); return
	var since := _brought if _brought >= 0.0 else _took; if since < 0.0: return
	if _clock - since > 3.0: _took = -1.0; _brought = -1.0; _barred = _clock + 2.0; return
	if _clock < _tell: return
	_tell = _clock + SOON; var home := _brought >= 0.0
	if _took >= 0.0: Net.send("flag_take", [_clock - _took])
	if home and now.get("id", "") == "contest": Net.send("flag_home", [_clock - _brought])
func _mark_at(q: Vector2) -> void: var at := w.terrain.at(q) + Vector3.UP * 3.0; Sfx.play("gate", null, 1.0, 1.0); w.fx.flash(at, Color(1.0, 0.82, 0.45), 8.0, 26.0, 0.5); w.fx.burst("petals", at); Pad.buzz(0.3, 0.4, 0.15)

func _run_hide(dt: float) -> void:
	if not w.my_id in now.seeker:
		var far: bool = w.player.p2().distance_to(now.spot) > G.hide.area; if far and not _far: w.hud.toast("Back into the ring, or you are found", "bad")
		_far = far; _look = 0.0; return
	for who: int in _got.keys(): if not now.who.any(func(q): return q[0] == who): _got.erase(who)   # gone home
	if _got and _clock >= _tell: _tell = _clock + SOON; for who: int in _got.keys(): Net.send("found", [who, _clock - _got[who]])
	var seen := false
	for q: Array in now.who:
		var o: Dictionary = w.ents.people.get(q[0], {}); if not hidden(q[0]) or not o.has("at"): continue
		if o.at.distance_to(w.player.pos) < G.hide.touch: _find(q[0])
		elif not seen and _in_view(o.at): seen = true; _look += dt; if _look >= G.hide.look: _look = 0.0; _find(q[0])
	if not seen: _look = 0.0
## Said again until the host agrees: it may still see the two of you further apart, and allows more the longer ago it was. You read it once.
func _find(who: int) -> void:
	if not _sure.has(who): _sure[who] = true; w.hud.toast("You found %s" % _name(who), "good")
	_got[who] = _clock; _tell = _clock + SOON; Net.send("found", [who, 0.0])
## Under the crosshair, near enough, and nothing between that somebody could stand behind.
func _in_view(at: Vector3) -> bool:
	var p := w.player; var o := p.cam.global_position; var d := -p.cam.global_basis.z; var to := at + Vector3.UP; var along := (to - o).dot(d)
	if at.distance_to(p.pos) > G.hide.see or along < 0.0 or (o + d * along).distance_to(to) > 0.6: return false
	var from := p.pos + Vector3.UP * 1.6; var n := ceili(from.distance_to(to) / 0.5); if w.fac.wall(from, to): return false
	for i in range(1, n):
		var q := from.lerp(to, i / float(n)); if q.y < w.terrain.height(q.x, q.z): return false
		var b: Factory.B = w.fac.at(Vector2i(floori(q.x * 0.5), floori(q.z * 0.5))); if b and not Factory.beltlike(b) and q.y < w.terrain.height(q.x, q.z) + Data.TOP.get(b.type, 2.0): return false
	return true

# ---------------------------------------------------------------- on the screen
func _draw(in_: bool) -> void:
	var hud = w.hud; var free: bool = hud.win == null; var called: bool = now.get("phase", "") == "call" and not _mine().is_empty(); var blind: bool = in_ and now.phase == "set" and now.id == "hide" and seeks()
	if blind != _dark.visible: _dark.visible = blind; hud.covered = blind; if not blind and free and not hud.chat.visible: w.player.control = true
	if blind: w.player.control = false; _dark_n.text = str(ceili(now.left))
	var n: int = ceili(now.left) if in_ and now.phase == "set" and now.left <= 3.0 and now.left > 0.0 else 0
	if n != _said: _said = n; if n: Sfx.play("note", null, 1.0, 1.0)
	_count.visible = n > 0 and free and not blind; if n and _count.text != str(n): _count.text = str(n); _count.reset_size()
	_eye.visible = in_ and _look > 0.05 and free; if _eye.visible: _eye.queue_redraw()
	_plate.visible = free and not blind and (in_ or called); if not _plate.visible: return
	var a := ""; var b := ""; _score_.visible = not called and now.id == "contest" and _side() >= 0; _a.visible = not _score_.visible
	match "" if called else String(now.id):
		"": a = G[now.id].name; b = UI.clock(now.left)
		"race": a = "%d / %d" % [_times.size(), G.race.gates]; b = tenths(_times[-1] if _times.size() == G.race.gates else _t)
		"derby": a = "%d m" % roundi(_wide()); b = "%d left" % w.ents.view.values().filter(func(e): return e.sub == "lent").size()
		"contest":
			var s := maxi(0, _side()); var us: int = now.points[s] + int(_brought >= 0.0); a = "%d : %d" % [us, now.points[1 - s]]; b = UI.clock(ceilf(now.left))
			_us.text = str(us); _them.text = str(now.points[1 - s]); _us.add_theme_color_override("font_color", _house(s)); _them.add_theme_color_override("font_color", _house(1 - s))
		"hide": a = "%d hidden" % now.who.filter(func(q): return not q[0] in now.seeker and not _got.has(q[0])).size(); b = UI.clock(ceilf(now.left))
	if a != _a.text or b != _b.text: _a.text = a; _b.text = b; _plate.reset_size()
	var y := _top(); if hud.banner.visible: y = maxf(y, hud.banner.position.y + hud.banner.size.y + 10.0)   # news comes down over it
	_plate.position.y = y
	if _count.visible: _count.position.y = maxf(hud.root.size.y * 0.58 - _count.size.y * 0.5, y + _plate.size.y)   # on a small picture, under the news of the day, there is no room to spare
func _top() -> float: return (w.hud.top.size.y if w.hud.top.visible else 0.0) + 14.0
## How far down the plate reaches while no news lies over it.
func lid() -> float: return _top() + _plate.size.y
## The use key: a tap does nothing in a game, held it leads out.
func use(_t_: Dictionary) -> bool: _held = _clock >= _left; _hold = 0.0; return true
func released(a: String) -> void: if a == "use": _held = false; _linger = 0.9
func _go(in_: bool, dt: float) -> void:
	_linger = maxf(0.0, _linger - dt); if not in_: _held = false; _linger = 0.0; _left = 0.0
	if _held: _hold += dt; if _hold >= HOLD: _held = false; _left = _clock + 1.5; Net.send("game_leave")   # the ring stays full until you are out
	_leave.visible = w.hud.win == null and (_held or _linger > 0.0 or _clock < _left); if _leave.visible: _ring.value = _hold / HOLD if _held or _clock < _left else 0.0; _leave.reset_size()

## A gate, a reed, a small serpent and every figure of the numbers, for a moment behind the cover.
var _shown := false      ## behind the cover: nothing else decides what is seen
func warm(stand: Node3D) -> void:
	_shown = true
	var at := Transform3D(Basis.from_scale(Vector3.ONE * 0.02), stand.position); for l in [_gates, _lamp, _reeds, worn.all_of]: _put(l, 0, at); _show(l, 1)
	_a.text = "0123456789 / : . m left hidden"; _b.text = _a.text; _count.text = "0123456789"; _dark_n.text = _count.text; for c: Control in [_plate, _count, _leave, _eye]: c.visible = true
	_dark.visible = true; _dark.modulate.a = 0.01
	# The list is a row of `Rows.Ent`.
	var eid := -9; var e := w.ents.make([eid, "worm", "young", w.player.pos.x, w.player.pos.z - 40.0, 0.0, "ride", 0.0, 1.0, 0, 0, 0, false, 0, false]); e.merge({track = NativeTrack.new(), driver = 0, hopper = 0, hp = 1.0, x = 0.0, flag = false, auto = false, gone = 1.0}); e.state = "ride"; e.track.seat(w.ents.beat, w.ents.place_of(e), 0.0); w.ents.view[eid] = e
	for m in _flags + _friends: m.show_([at], 0)
	_score_.visible = true; _us.text = _count.text; _them.text = _count.text
	for i in 5:
		await get_tree().process_frame; if is_instance_valid(stand): for l in [_gates, _lamp, _reeds]: _put(l, 0, Transform3D(at.basis, stand.position))
	for l in [_gates, _lamp, _reeds]: _show(l, 0)
	for m in _flags + _friends: m.show_([], 0)
	for c: Control in [_plate, _count, _leave, _eye, _dark]: c.visible = false
	_dark.modulate.a = 1.0; if w.ents.view.has(eid): w.ents.drop_view(e); w.ents.view.erase(eid)
	_shown = false; _lay()
