class_name TitleScene
extends Node
## What moves behind the title: the real game, a small world of its own with nobody at the controls. One sits in the shade of
## the old tree and looks out over the garden. Far off a harvester eats its way through it, now and then a wheel of eyes comes over, and further
## out the serpent. Nothing here is saved or shared.

const SUN := Vector2(-0.894, 0.447)   ## where it goes down
const SIDE := Vector2(0.447, 0.894)   ## left of that, seen from the camera
const HERE := Vector2(160, -220)   ## where the seat stands: open land to the horizon, and level ground for the great harvester
const CLOCK := 0.66
const LAP := 46.0   ## seconds until everything comes round again
static var view := PackedFloat64Array()   ## for artwork, `--view`: where the camera stands (towards the sun, left, up), where it looks, its angle, and where the serpent rises
var w: World; var s: Sim; var t := 0.0; var tag := {}; var sent := {}
static func at(on: float, side: float) -> Vector2: return HERE + SUN * on + SIDE * side
static func to(d: Vector2) -> float: return atan2(-d.x, -d.y)
## Quiet weather and nobody around, so the same picture comes up every time.
static func prepare(sim: Sim) -> void: sim.clock = CLOCK; sim.raid_t = 1e9; sim.storm_t = 1e9; sim.rogue_t = 1e9; sim.worm_cd = 1e9; sim.contract_t = 1e9; sim.threat = -1e9
func start() -> void:
	process_priority = 50; s = Net.sim; s.trust = false; var p := w.player; p.camera_owned = false; p.control = false; p.puppet = true; p.pos = w.terrain.at(HERE) + Vector3.DOWN * 0.09; p.body_yaw = to(-SUN + SIDE * 0.55); p.anim = Figures.SIT; w.hud.visible = false
	for n in [w.hud, p]: n.set_process(false); n.set_process_unhandled_input(false)
	var tree := at(1.6, -3.4); var d := SIDE - SUN * 0.10; var eye := at(-3.8, 1.5); var g := Garden.new(); w.add_child(g)
	var open := [[9, 5, 5], [18, 7, 9], [32, 9, 14], [54, 12, 22], [90, 16, 34], [140, 22, 50], [210, 34, 60]].map(func(q): var c := at(q[0], q[1]); return [c.x, c.y, float(q[2])])
	g.plant(w, at(5, 0), {meadow = open, water = 0.24, clear = [[HERE.x, HERE.y, 1.7], [tree.x, tree.y, 1.4], [eye.x, eye.y, 3.2]], waste = [[at(131, 11).x, at(131, 11).y, 26.0, 9.0]], stand = [["throne", HERE.x, HERE.y, p.body_yaw], ["oldtree", tree.x, tree.y, atan2(d.y, -d.x), 0.95]]})
	w.rt._rocks = {}; _dig("big", "behemoth", at(131, 11)); _dig("small", "", at(66, 17)); tick(0.0)
func _dig(k: String, sub: String, p: Vector2) -> void: var e := s.spawn("harvester", p, sub); e.driver = 77; e.dig = true; e.maxhp = 9e5; e.hp = 9e5; e.state = "stage"; e.t = 1.0; tag[k] = e
## Drives round and round, metres a second.
func _roll(k: String, mid: Vector2, wide: Vector2, v: float, from: float) -> void:
	var a := from + t * v / ((wide.x + wide.y) * 0.5); var e: Sim.Ent = tag[k]; e.pos = mid + SUN * sin(a) * wide.x + SIDE * cos(a) * wide.y; e.yaw = to(SUN * cos(a) * wide.x - SIDE * sin(a) * wide.y)
func _once(k: String, from: float) -> bool:
	var n := floori((t - from) / LAP); if t < from or sent.get(k, -1) >= n: return false
	sent[k] = n; return true
## Someone chooses what they look like: the pilgrim gets up from the seat, takes two steps and stands there to be looked at.
var glass: Likeness; var _up := 0.0; var _eye := []
static func FEET() -> Vector2: return at(-1.25, -0.35)
func _stand(dt: float) -> void:
	var on := is_instance_valid(glass); if not on and _up == 0.0: return
	var p := w.player; var was := p.pos; _up = move_toward(_up, float(on), dt * 0.9); var g := smoothstep(0.0, 1.0, _up); var a := w.terrain.at(HERE) + Vector3.DOWN * 0.09; var b := w.terrain.at(FEET()); p.pos = a.lerp(b, g)
	var sat := to(-SUN + SIDE * 0.55); p.body_yaw = lerp_angle(sat, to(-SUN) - (glass.turned() if on else 0.0), g); p.ground_speed = was.distance_to(p.pos) / maxf(dt, 0.001) if _up < 1.0 else 0.0; p.anim = Figures.IDLE if on or _up > 0.15 else Figures.SIT
## Called by World every frame. Without a sim, while a friend's world is on its way, only the camera goes on.
func tick(dt: float) -> void:
	_stand(dt)
	t += dt; var q := 0.5 - 0.5 * cos(t / LAP * PI); var e := at(-4.6 + q * 0.7, 1.7 - q * 0.35); var l := at(0, 1.15); var h := w.terrain.height(HERE.x, HERE.y); w.figs.gust = 0.25
	w.player.cam.fov = 44.0; w.player.cam.look_at_from_position(Vector3(e.x, w.terrain.height(e.x, e.y) + 1.25, e.y), Vector3(l.x, h + 1.42, l.y))
	if _up > 0.0: var p := w.player; var g := smoothstep(0.0, 1.0, _up); var c := p.cam.global_transform; var y := glass.eye(w.terrain.at(FEET()), to(SUN) + 0.12, 4.2) if is_instance_valid(glass) else _eye; _eye = y; p.cam.near = y[2] if _up >= 1.0 else 0.05; p.cam.fov = lerpf(44.0, y[1], g); p.cam.global_transform = Transform3D(c.basis.slerp(y[0].basis, g), c.origin.lerp(y[0].origin, g))
	if view: var a := at(view[0], view[1]); var b := at(view[3], view[4]); w.player.cam.fov = view[6]; w.player.cam.look_at_from_position(w.terrain.at(a) + Vector3.UP * view[2], Vector3(b.x, h + view[5], b.y))
	if s == null or Net.sim != s: return
	s.clock = CLOCK; _roll("big", at(131, 11), Vector2(12, 22), 2.4, 1.1); _roll("small", at(66, 17), Vector2(7, 12), 2.6, 4.0)
	if _once("fly", 9.0): var f := s.spawn("thopter", at(-30, 3)); f.driver = 77; f.yaw = to(SUN - SIDE * 0.05); tag.fly = f
	if tag.has("fly"): var f: Sim.Ent = tag.fly; var k := fmod(t - 9.0, LAP); f.pos = at(-30 + k * 13.0, 3 - k * 0.65); f.y = h + 7.0 + k * 1.5
	if tag.has("fly") and fmod(t - 9.0, LAP) > 24.0: s.ents.erase(tag.fly.id); tag.erase("fly")
	if _once("worm", 20.0): var p := at(view[7], view[8]) if view else at(96, 8); var o := s.spawn_worm(p); o.pos = p; o.yaw = to(-SUN if view else -SIDE); o.state = "emerge"; o.dist = -1.0; o.t = 0.0
