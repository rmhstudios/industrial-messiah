class_name TitleScene
extends Node
## What moves behind the title: the real game, a small world of its own with nobody at the controls. The great harvester
## works against the evening sun with a small one near it, now and then an ornithopter comes over, and further out a worm. Nothing here is saved or shared.

const SUN := Vector2(-0.894, 0.447)   ## where it goes down
const SIDE := Vector2(0.447, 0.894)   ## left of that, seen from the camera
const HERE := Vector2(525, 100)   ## a dune above the Glass Flats, open ground all the way to the sun
const CLOCK := 0.712
const LAP := 46.0   ## seconds until everything comes round again
var w: World; var s: Sim; var t := 0.0; var tag := {}; var sent := {}
static func at(on: float, side: float) -> Vector2: return HERE + SUN * on + SIDE * side
static func to(d: Vector2) -> float: return atan2(-d.x, -d.y)
## Quiet weather and nobody around, so the same picture comes up every time.
static func prepare(sim: Sim) -> void: sim.clock = CLOCK; sim.raid_t = 1e9; sim.storm_t = 1e9; sim.rogue_t = 1e9; sim.worm_cd = 1e9; sim.contract_t = 1e9; sim.threat = -1e9
func start() -> void:
	process_priority = 50; s = Net.sim; s.trust = false; var p := w.player; p.camera_owned = false; p.control = false; p.puppet = true; p.pos = w.terrain.at(HERE) + Vector3.DOWN * 80.0; w.hud.visible = false
	for n in [w.hud, p]: n.set_process(false); n.set_process_unhandled_input(false)
	_dig("big", "behemoth", at(100, -10)); _dig("small", "", at(66, 26)); tick(0.0)
func _dig(k: String, sub: String, p: Vector2) -> void: var e := s.spawn("harvester", p, sub); e.driver = 77; e.dig = true; e.maxhp = 9e5; e.hp = 9e5; e.state = "stage"; e.t = 1.0; tag[k] = e
## Drives round and round, metres a second.
func _roll(k: String, mid: Vector2, wide: Vector2, v: float, from: float) -> void:
	var a := from + t * v / ((wide.x + wide.y) * 0.5); var e: Sim.Ent = tag[k]; e.pos = mid + SUN * sin(a) * wide.x + SIDE * cos(a) * wide.y; e.yaw = to(SUN * cos(a) * wide.x - SIDE * sin(a) * wide.y)
func _once(k: String, from: float) -> bool:
	var n := floori((t - from) / LAP); if t < from or sent.get(k, -1) >= n: return false
	sent[k] = n; return true
## Called by World every frame. Without a sim, while a friend's world is on its way, only the camera goes on.
func tick(dt: float) -> void:
	t += dt; var q := 0.5 - 0.5 * cos(t / LAP * PI); var e := at(-2.0 + q * 4.0, 2.5 - q * 5.0); var l := at(100, 0); var h := w.terrain.height(e.x, e.y)
	w.player.cam.fov = 40.0; w.player.cam.look_at_from_position(Vector3(e.x, h + 2.4, e.y), Vector3(l.x, h + 2.4 + 100.0 * tan(deg_to_rad(6.5)), l.y))
	if s == null or Net.sim != s: return
	s.clock = CLOCK; _roll("big", at(100, -12), Vector2(14, 34), 2.4, 1.1); _roll("small", at(68, 27), Vector2(8, 15), 2.6, 4.0)
	if _once("fly", 9.0): var f := s.spawn("thopter", at(-30, 40)); f.driver = 77; f.yaw = to(SUN - SIDE * 0.13); tag.fly = f
	if tag.has("fly"): var f: Sim.Ent = tag.fly; var k := fmod(t - 9.0, LAP); f.pos = at(-30 + k * 18.0, 40 - k * 2.4); f.y = h + 6.0 + k * 2.0
	if tag.has("fly") and fmod(t - 9.0, LAP) > 24.0: s.ents.erase(tag.fly.id); tag.erase("fly")
	if _once("worm", 20.0): var o := s.spawn_worm(at(215, 74)); o.pos = at(215, 74); o.yaw = to(-SIDE); o.state = "emerge"; o.dist = -1.0; o.t = 0.0
