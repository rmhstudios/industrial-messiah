extends Node
## The trailer, as code. `-- --trailer NAME --out DIR` renders one shot to DIR/0000.jpg and on. `--probe x` writes only three
## frames, `--probe 10,50` those two. Each shot: duration, time of day, seconds to run before filming, set-up, camera. `slow` is slow motion, `hand` how
## much the camera shakes, `storm` how much sand is in the air, `rt` the level of ray tracing (3 unless given). Cut by
## tools/trailer/cut.py. The still pictures for Steam come from the living title instead, see docs/CONTRIBUTING.md.

var w: World; var a := {}; var n := ""; var t := 0.0; var f := 0; var fps := 30.0; var S: Dictionary; var s: Sim; var cam: Camera3D; var hero := {}; var crew: Array = []; var tag := {}; var busy := false; var done := {}
const E0 := Vector2(0, 240)
const SUN := Vector2(-0.894, 0.447)   ## where it goes down
const RING := Vector2(67.6, 42.4)   ## where people fight, open ground before the base
const SIDE := Vector2(0.447, 0.894)
func g(x: float, z: float, h := 0.0) -> Vector3: return Vector3(x, s.terrain.height(x, z) + h, z)
func g2(p: Vector2, h := 0.0) -> Vector3: return g(p.x, p.y, h)
## A spot seen from the first erg: metres towards the evening sun, metres to the left of that, metres up.
func o(on: float, side: float, h := 0.0) -> Vector3: return g2(E0 + SUN * on + SIDE * side, h)
## The same as o(), seen from the fight.
func a3(on: float, side: float, h: float) -> Vector3: return g2(RING + SUN * on + SIDE * side, h)
func o2(on: float, side: float) -> Vector2: return E0 + SUN * on + SIDE * side
func ease_(x: float) -> float: return smoothstep(0.0, 1.0, x)
func yaw_to(d: Vector2) -> float: return atan2(-d.x, -d.y)
func still(p: Vector2, yaw: float, pose := 0) -> void: hero = {p = p, y = yaw, a = pose}
func rise(on: float, side: float, yaw: float, k := "worm") -> void: worm("emerge", o2(on, side), yaw, k)

func shots() -> Dictionary:
	var face := yaw_to(SUN); var back := yaw_to(-SUN)
	return {
	# one: a dead world
	"dead": {d = 6.0, clock = 0.722, pre = 1.0, hand = 0.2, walk = [o2(16, -16), o2(16, 6), 1.5], cam = func(q): return [o(-14 + q * 4.0, 2.0 - q * 2.0, 1.4 + q * 0.8), o(40, -4.0, 5.5), 34]},
	"ripple": {d = 5.0, clock = 0.716, pre = 3.4, hand = 0.7, setup = func(): worm("approach", o2(74, -27), yaw_to(-SUN + SIDE * 0.22)), go = 8.6, swell = 1.15, cam = func(q): return [o(-6, 4, 1.0 + q * 0.3), o(40 - q * 16, -10 + q * 6, 1.0), 38]},
	"steps": {d = 5.5, gust = 0.35, clock = 0.708, pre = 2.2, hand = 0.6, dof = 9.0, walk = [o2(-14, 1), o2(14, -1), 2.2], cam = func(q): var p := hero_at(); return [p + side3(2.0 - q * 0.8, 2.6 + q * 0.5, 1.15), p + side3(0, 0, 1.25), 38]},
	# two: what we built
	"dug": {d = 3.6, clock = 0.700, pre = 3.0, hand = 1.0, setup = func(): dig(o2(4, 0), yaw_to(-SUN + SIDE * 0.35)), cam = func(q): var h := at("h0"); return [h * Vector3(1, 0, 1) + Vector3(0, g(h.x, h.z).y + 1.0, 0) + side3(-17.0 + q * 3.0, 6.0 - q * 2.0, 0.2), h + Vector3(0, 4.0, 0), 44]},
	"burned": {d = 3.0, clock = 0.712, pre = 9.0, base = true, hand = 0.5, cam = func(q): return [g(-46 + q * 4, 0 - q * 6, 2.0), g(-39, -40, 4.6), 40]},
	"belts": {d = 2.2, clock = 0.690, pre = 9.0, base = true, hand = 0.4, cam = func(q): return [g(-20.6, -38 + q * 4.0, 1.15), g(-23.4, -31.5 + q * 4.0, 0.55), 36]},
	"built": {d = 4.2, clock = 0.716, pre = 6.0, base = true, people = 6, hand = 0.3, cam = func(q): return [g(56 - q * 10, 40 - q * 6, 2.4 + ease_(q) * 17), g(-10, 4, 8), 46]},
	"drum": {d = 3.0, clock = 0.728, pre = 2.0, hand = 0.8, dof = 7.0, setup = func(): var b := Stage.put(s, "thumper", Vector2i((o2(0, 0) / Data.TILE).floor())); tag.drum = b, cam = func(q): return [o(-3.4 + q * 0.6, 1.3, 0.7), o(1.0, 0, 1.0), 36]},
	# three: it comes
	"sky": {d = 4.6, clock = 0.704, pre = 3.0, base = true, hand = 1.1, people = 6, away = 27.0, storm = func(q): return 0.10 + 0.55 * q * q, setup = func(): for i in 5: fly(Vector2(-150 - [0, 34, 22, 66, 90][i], -30 + [6, 34, -26, 52, -4][i]), -1.45 + [0.0, 0.05, -0.05, 0.08, 0.02][i], "f%d" % i, 19.0 + [0, 7, 3, 10, 5][i]), cam = func(q): return [g(46 - q * 2.0, 26 - q * 1.5, 1.7), g(-20, 2, 15 + 5.0 * q), 54]},
	"hunt": {d = 3.6, clock = 0.690, pre = 3.0, fleet = 6, hand = 0.5, setup = func(): for i in 3: worm("approach", E0 + Vector2(96 + i * 14, 26 - i * 34), yaw_to(Vector2(-1, -0.1 + i * 0.22)), "w%d" % i), go = 14.0, swell = 1.4, cam = func(q): return [Vector3(62 - q * 10, 44 - q * 4, 326 - q * 10), g(18, 236, 0), 50]},
	"taken": {d = 5.6, thin = 0.5, clock = 0.712, pre = 0.4, slow = 0.62, hand = 1.6, eaten = true, setup = func(): dig(o2(0, 0), yaw_to(SIDE), false); rise(0, 0, yaw_to(SIDE * 0.53 - SUN * 0.85)), cam = func(q): return [o(-24 + q * 2.0, 15 - q * 2, 2.2), o(0, 0, 5.0 + 12.5 * ease_(minf(1.0, q * 2.6)) + 5.0 * q), 66]},
	"night": {d = 3.2, clock = 0.925, pre = 1.2, base = true, raid = true, hand = 1.8, cam = func(q): return [g(80 - q * 1.5, 15 - q * 2.5, 5.4 - q * 0.6), g(104, -7, 1.6), 46]},
	"run": {d = 4.6, thin = 0.55, clock = 0.708, pre = 0.9, slow = 0.72, run = 7, hand = 1.7, dof = 26.0, setup = func(): rise(34, -4, back), cam = func(q): var p: Vector3 = crew[3].pos; return [g2(Vector2(p.x, p.z) - SUN * (7.4 - q * 1.2) + SIDE * 2.2, 0.8), p + side3(16.0, -1.0, 5.0 + 2.0 * q), 58]},
	"swords": {d = 2.6, gust = 0.30, clock = 0.722, pre = 1.3, fight = 6, hand = 1.5, cam = func(q): return [a3(-2.9 + q * 0.5, -1.5 + q * 0.5, 0.75), a3(2.0, 0.2, 1.3), 54]},
	"parry": {d = 2.1, clock = 0.724, pre = 2.35, slow = 0.7, fight = 2, close = true, hand = 1.0, dof = 7.0, cam = func(q): return [a3(-0.5 + q * 0.4, 3.0 - q * 0.4, 1.0), a3(1.0, 0.0, 1.3), 40]},
	"wings": {d = 2.8, clock = 0.700, pre = 1.0, hand = 1.6, storm = func(_q): return 0.22, setup = func(): fly(Vector2(170, 330), 1.05), cam = func(q): var p := at("fly"); var b := Basis(Vector3.UP, hy("fly")); return [p + b * Vector3(-10 + q * 16, 0.6 + q * 1.4, -13 - q * 1.5), p + b * Vector3(0, 0, -2), 46]},
	"eyes": {d = 2.2, clock = 0.706, pre = 1.3, eyes = true},
	"falls": {d = 4.0, clock = 0.742, pre = 4.0, base = true, hand = 1.7, blasts = true, slow = 0.8, storm = func(_q): return 0.12, cam = func(q): return [g(-51 + q * 3, -9 - q * 4, 1.9), g(-36, -39, 7.0), 54]},
	# four: the one who stays
	"stand": {d = 7.0, thin = 0.55, clock = 0.722, pre = 3.2, wait = 0.5, maw = [0.72, 2.2], gust = 0.45, slow = 0.60, hand = 0.8, setup = func(): rise(29, -2, back); still(o2(0, 0), face), cam = func(q): return [o(-7.4 + q * 1.4, 1.9 - q * 0.6, 0.6), o(20, -1.6, 6.5 + 2.6 * ease_(minf(1.0, q * 2.2))), 66]},
	"ride": {d = 8.0, clock = 0.722, pre = 5.0, hand = 1.2, ride = true, maw = [0.62, 0.0], storm = func(_q): return 0.10, setup = func(): worm("circle", Vector2(-330, 250), -1.45), cam = func(q0): var q := ease_(q0); var p := at("worm"); var b := Basis(Vector3.UP, hy("worm")); var e := p + b * Vector3(7.0 + q * 8.0, 0, -36.0 + q * 50.0); return [Vector3(e.x, maxf(s.terrain.height(e.x, e.z) + 1.6, p.y - 2.0 + q * 11.0), e.z), p + b * Vector3(0, 2.0 + q * 7.4, q * 17.0), 54]},
	"behind": {d = 4.0, clock = 0.733, pre = 3.2, gust = 0.35, slow = 0.62, wait = 1.0, hand = 0.6, setup = func(): rise(27, 2.5, back); still(o2(0, 0), back), cam = func(q): return [o(-3.6 - q * 0.5, 0.7, 1.25), o(1.0, 0.5, 1.75 + 0.75 * ease_(q)), 58]},
	# Eden
	"eden_dawn": {d = 4.0, clock = 0.66, pre = 2.0, gust = 0.30, setup = func(): still(o2(0, 0), face), eden = func(): return {water = 0.20, near = o2(6, 0), open = 11.0, stand = [["lifetree", o2(92, -20).x, o2(92, -20).y, 0.4, 1.0]], clear = [[o2(92, -20).x, o2(92, -20).y, 46.0], [o2(26, -5).x, o2(26, -5).y, 15.0], [o2(60, -12).x, o2(60, -12).y, 24.0]]}, cam = func(_q): return [o(-6.2, 2.6, 1.0), o(60, -11, 23.0), 64]},
	"eden_pilgrim": {d = 3.0, clock = 0.655, pre = 2.0, gust = 0.2, people = 1, cloaks = 2, setup = func(): still(o2(0, -0.2), yaw_to(-SUN + SIDE * 0.10)), posed = [[o2(0.9, 1.05), yaw_to(-SUN - SIDE * 0.35), 0]], eden = func(): return {water = 0.20, near = o2(9, 0), open = 13.0, stand = [["lifetree", o2(62, 26).x, o2(62, 26).y, 0.4, 0.8]], clear = [[o2(62, 26).x, o2(62, 26).y, 30.0], [o2(0, 0).x, o2(0, 0).y, 2.4]]}, cam = func(_q): return [o(-3.3, -0.55, 1.50), o(0, 0.42, 1.22), 46]},
	"eden_holy": {d = 3.0, clock = 0.655, pre = 2.0, gust = 0.2, setup = func(): still(o2(0, 0), yaw_to(-SUN - SIDE * 0.06)), eden = func(): return {water = 0.20, near = o2(9, 0), open = 13.0, stand = [["lifetree", o2(62, 26).x, o2(62, 26).y, 0.4, 0.8]], clear = [[o2(62, 26).x, o2(62, 26).y, 30.0], [o2(-1, 0).x, o2(-1, 0).y, 1.9]]}, cam = func(_q): return [o(-1.75, -0.42, 1.56), o(0, 0.24, 1.56), 42]},
	"eden_fall": {d = 4.0, clock = 0.655, pre = 3.0, setup = func(): dig(o2(38, 9), yaw_to(-SUN + SIDE * 0.5)), eden = _fall, cam = func(_q): return [o(-8, 5, 2.6), o(60, -6, 13.0), 56]},
	"eden_throne": {d = 3.0, clock = 0.66, pre = 2.0, gust = 0.25, setup = func(): still(o2(0, 0), yaw_to(-SUN - SIDE * 0.55), Figures.SIT), eden = _throne, cam = func(_q): return [o(-4.3, -1.55, 1.15), o(0, -1.05, 1.42), 54]},
	"eden_base": {d = 4.0, clock = 0.64, pre = 5.0, base = true, people = 6, eden = _base, cam = func(_q): return [g(58, 44, 13.0), g(-12, 2, 6), 50]},
	"eden_serpent": {d = 3.0, clock = 0.66, pre = 2.0, gust = 0.25, setup = func(): still(o2(0, 0), face), serpent = [[[34, -13, -6], [33, -11, 3], [29, -8.5, 10], [24, -6, 13.5], [18.5, -4, 12.5], [15, -3, 9.6]], [[40, 4, -6], [42, 9, 5], [45, 16, 6.5], [48, 22, -6]]], eden = func(): return {water = 0.20, near = o2(6, 0), open = 24.0, trees = 420, clear = [[o2(34, -12).x, o2(34, -12).y, 6.0], [o2(16, -3).x, o2(16, -3).y, 13.0]]}, cam = func(_q): return [o(-9.0, 2.4, 1.6), o(14, -2.8, 7.4), 62]},
	"eden_wrath": {d = 2.6, gust = 0.30, clock = 0.722, pre = 1.3, fight = 6, wrath = 1.0, eden = func(): return {water = 0.0, near = RING, open = 9.0, trees = 260, grass = 9000, waste = [[RING.x, RING.y, 60.0, 30.0]]}, cam = func(q): return [a3(-3.4 + q * 0.5, -1.7 + q * 0.5, 0.6), a3(2.0, 0.2, 1.35), 56]},
	"eden_craft": {d = 3.0, clock = 0.60, pre = 2.0, eden = func(): return {water = 0.34, near = o2(6, 0), open = 8.0, trees = 460, stand = [["ophan", o2(27, 4).x, o2(27, 4).y, yaw_to(-SUN) + 0.7, 1.0, 15.0], ["lifetree", o2(230, -70).x, o2(230, -70).y, 0.4, 1.0]], clear = [[o2(230, -70).x, o2(230, -70).y, 46.0]]}, cam = func(_q): return [o(-4, 0, 2.0), o(27, 3, 13.0), 60]},
	# the painted trailer
	"tr_dawn": {d = 4.2, clock = 0.655, pre = 2.0, gust = 0.30, lapse = func(q): return lerpf(0.752, 0.655, ease_(q)), setup = func(): still(o2(0, 0), face), eden = func(): return {water = 0.20, near = o2(6, 0), open = 11.0, stand = [["lifetree", o2(92, -20).x, o2(92, -20).y, 0.4, 1.0]], clear = [[o2(92, -20).x, o2(92, -20).y, 46.0], [o2(26, -5).x, o2(26, -5).y, 15.0], [o2(60, -12).x, o2(60, -12).y, 24.0]]}, cam = func(q): return [o(-6.2 + q * 1.3, 2.6 - q * 0.5, 1.0 + q * 0.35), o(60, -11, 23.0), 64]},
	"tr_holy": {d = 3.2, clock = 0.655, pre = 2.0, gust = 0.40, setup = func(): still(o2(0, 0), yaw_to(-SUN - SIDE * 0.06)), eden = func(): return {water = 0.20, near = o2(9, 0), open = 13.0, stand = [["lifetree", o2(62, 26).x, o2(62, 26).y, 0.4, 0.8]], clear = [[o2(62, 26).x, o2(62, 26).y, 30.0], [o2(-1, 0).x, o2(-1, 0).y, 2.2]]}, cam = func(q): return [o(-2.35 + q * 0.75, -0.62 + q * 0.25, 1.48 + q * 0.08), o(0, 0.24, 1.55), 42]},
	"tr_walk": {d = 3.0, clock = 0.660, pre = 2.0, gust = 0.35, walk = [o2(-6, 1), o2(9, -1), 1.5], eden = func(): return {water = 0.20, near = o2(4, -3), open = 12.0, stand = [["lifetree", o2(70, -34).x, o2(70, -34).y, 0.4, 0.9]], clear = [[o2(70, -34).x, o2(70, -34).y, 34.0], [o2(-3, 1).x, o2(-3, 1).y, 1.6], [o2(0, 0.5).x, o2(0, 0.5).y, 1.6], [o2(2, 0).x, o2(2, 0).y, 1.6]]}, cam = func(q): var p := hero_at(); return [p + side3(-3.6 + q * 0.7, 1.5 - q * 0.3, 1.0), p + side3(3.0, -0.6, 1.6), 50]},
	# the flowing one: ninety seconds, slow
	"va_float": {d = 8.0, clock = 0.655, pre = 4.0, vale = true, gust = 0.2, eden = _vale, cam = func(q): var m: float = 7.0 + 4.0 * S.d * q; return [_wind(m - 3.4, 1.9) + Vector3.UP * (1.75 - 0.25 * sin(q * PI)), _wind(m + 2.6, 1.6) + Vector3.UP * 0.35, 58]},
	"va_lily": {d = 5.0, clock = 0.660, pre = 4.0, vale = true, gust = 0.2, eden = _vale, walk = [Vector2(13.0, 103.2), Vector2(13.0, 91.0), 1.15], cam = func(q): return [g(7.4 + q * 1.3, 98.2, 1.05 + q * 0.15), g(13.4, 94.4, 0.75), 50]},
	"va_hall": {d = 5.0, clock = 0.640, pre = 5.0, vale = true, eden = _vale, cam = func(q): return [g(-12.2 + q * 1.4, 92.2 - q * 0.5, 2.3 + q * 0.5), g(-17.0, 85.0, 2.0), 50]},
	"va_drill": {d = 4.0, clock = 0.650, pre = 5.0, vale = true, eden = _vale, cam = func(q): return [g(11.4 - q * 1.6, 91.6 + q * 0.5, 1.5 + q * 0.5), g(5.2, 85.0, 2.3), 52]},
	"va_bloom": {d = 4.0, clock = 0.655, pre = 5.0, vale = true, gust = 0.4, eden = _vale, cam = func(q): return [g(1.5 - q * 2.2, 108.0 - q * 1.0, 1.1 + q * 0.5), g(-9.0, 97.0, 4.9), 56]},
	"va_day": {d = 8.5, clock = 0.30, pre = 5.0, vale = true, folk = true, lapse = func(q): return lerpf(0.275, 0.80, smoothstep(0.0, 1.0, q)), eden = _vale, cam = func(q): var e := ease_(q); return [g(-40.0 + e * 22.0, 116.0 - e * 3.0, 6.5 + e * 7.5), g(-6.0 + e * 4.0, 78.0, 2.5), 54]},
	"va_night": {d = 4.5, clock = 0.86, pre = 5.0, vale = true, eden = _vale, cam = func(q): var m: float = 58.0 + 2.4 * S.d * q; return [_wind(m - 3.0, 1.9) + Vector3.UP * (1.7 + q), _wind(m + 6.0, 1.9) + Vector3.UP * (0.9 + q * 0.6), 60]},
	"va_ford": {d = 6.5, clock = 0.655, pre = 2.5, ford = true, gust = 0.30, eden = _ford_, cam = func(q): var p := hero_at(); return [Vector3(p.x, w.garden.level, p.z) + side3(5.6 - q * 1.3, 2.7 - q * 0.9, 0.75 + q * 0.25), Vector3(p.x, w.garden.level, p.z) + side3(-1.0, -0.4, 1.05), 46]},
	"va_hands": {d = 5.0, clock = 0.655, pre = 2.5, ford = true, wade = true, gust = 0.30, eden = _ford_},
	"va_dawn": {d = 6.0, clock = 0.655, pre = 2.0, gust = 0.30, lapse = func(q): return lerpf(0.752, 0.655, ease_(q)), setup = func(): still(o2(0, 0), yaw_to(SUN)), eden = func(): return {water = 0.20, near = o2(6, 0), open = 11.0, stand = [["lifetree", o2(92, -20).x, o2(92, -20).y, 0.4, 1.0]], clear = [[o2(92, -20).x, o2(92, -20).y, 46.0], [o2(26, -5).x, o2(26, -5).y, 15.0], [o2(60, -12).x, o2(60, -12).y, 24.0]]}, cam = func(q): return [o(-6.6 + q * 1.6, 2.7 - q * 0.6, 0.95 + q * 0.45), o(60, -11, 23.0), 64]},
	"tr_first": {d = 3.2, clock = 0.660, pre = 2.0, gust = 0.30, stroll = 2.6, eden = func(): return {water = 0.22, near = o2(6, 0), open = 9.0, stand = [["lifetree", o2(80, 10).x, o2(80, 10).y, 0.4, 1.0]], clear = [[o2(80, 10).x, o2(80, 10).y, 40.0], [o2(-6, 0).x, o2(-6, 0).y, 2.0], [o2(-2, 0).x, o2(-2, 0).y, 2.0], [o2(2, 0).x, o2(2, 0).y, 2.0], [o2(6, 0).x, o2(6, 0).y, 2.0]]}},
	"tr_base": {d = 3.2, clock = 0.64, pre = 5.0, base = true, people = 6, eden = _base, cam = func(q): return [g(62 - q * 9, 46 - q * 6, 9.0 + ease_(q) * 7.0), g(-12, 2, 6), 50]},
	"tr_shade": {d = 2.6, clock = 0.60, pre = 5.0, base = true, people = 6, lapse = func(q): return lerpf(0.60, 0.735, q), eden = _base, cam = func(q): return [g(-45 + q * 2.0, -21 - q * 1.0, 1.5 + q * 0.4), g(-29, -37, 6.0), 66]},
	"tr_belts": {d = 2.0, clock = 0.655, pre = 9.0, base = true, hand = 0.3, eden = _base, cam = func(q): return [g(-20.4, -39 + q * 4.0, 1.35), g(-23.6, -31.5 + q * 4.0, 0.55), 40]},
	"tr_fall": {d = 3.2, clock = 0.655, pre = 3.0, setup = func(): dig(o2(38, 9), yaw_to(-SUN + SIDE * 0.5)), eden = _fall, cam = func(q): return [o(-9 + q * 7.0, 5 - q * 2.5, 2.4 + q * 1.6), o(60, -6, 13.0), 56]},
	"tr_serpent": {d = 3.8, clock = 0.66, pre = 2.0, gust = 0.25, setup = func(): still(o2(0, 0), face), slither = [[44, -26, -9], [39, -17, 1], [33, -11, 8], [27, -7, 13.5], [24, -5.0, 13.5], [20.5, -4, 10.4], [17.5, -3.6, 8.0]], eden = func(): return {water = 0.20, near = o2(6, 0), open = 24.0, trees = 420, clear = [[o2(36, -16).x, o2(36, -16).y, 9.0], [o2(16, -3).x, o2(16, -3).y, 13.0]]}, cam = func(q): return [o(-9.0 + q * 1.2, 2.4 - q * 0.3, 1.5), o(14, -2.8, 6.4 + q * 0.6), 62]},
	"tr_craft": {d = 3.4, clock = 0.625, pre = 2.0, setup = func(): still(o2(0, 0), face), wheels = func(q): return [o(60 - ease_(q) * 40.0, -9 + ease_(q) * 5.5, 25.0 - ease_(q) * 14.0), o(-6, 1, 2.0)], eden = func(): return {water = 0.30, near = o2(6, 0), open = 10.0, trees = 520, stand = [["lifetree", o2(150, -34).x, o2(150, -34).y, 0.4, 1.0]], clear = [[o2(24, -4).x, o2(24, -4).y, 12.0], [o2(48, -8).x, o2(48, -8).y, 17.0], [o2(150, -34).x, o2(150, -34).y, 46.0]]}, cam = func(q): return [o(-9.5 + q * 1.5, 2.6 - q * 0.4, 1.3), o(20, -2.6, 8.6), 62]},
	"tr_wrath": {d = 2.6, gust = 0.30, clock = 0.722, pre = 2.2, slow = 0.60, beat = 0.30, fight = 6, wrath = 1.0, hand = 1.2, eden = _wrath, cam = func(q): return [a3(-3.4 + q * 0.5, -1.7 + q * 0.5, 0.6), a3(2.0, 0.2, 1.35), 56]},
	"tr_eyes": {d = 2.2, clock = 0.722, pre = 1.3, eyes = true, wrath = 1.0, eden = _wrath, cam = func(_q): return [a3(0, 0, 1.6), a3(5, 0, 1.6), 60]},
	"tr_parry": {d = 1.6, clock = 0.724, pre = 4.0, slow = 0.40, beat = 0.88, fight = 2, close = true, wrath = 1.0, hand = 0.9, eden = _wrath, cam = func(q): return [a3(-0.5 + q * 0.4, 3.0 - q * 0.4, 1.0), a3(1.0, 0.0, 1.3), 40]},
	"tr_throne": {d = 6.0, clock = 0.66, pre = 2.0, gust = 0.25, setup = func(): still(o2(0, 0), yaw_to(-SUN - SIDE * 0.55), Figures.SIT), eden = _throne, cam = func(q): var e := ease_(q); return [o(-4.9 + e * 1.5, -1.75 + e * 0.45, 1.25), o(0, -1.15 + e * 0.75, 1.42), 54]},
	}
## Metres ahead, to the left and up, seen along the evening sun, as a step from anywhere.
func side3(on: float, side: float, up: float) -> Vector3: return Vector3(SUN.x * on + SIDE.x * side, up, SUN.y * on + SIDE.y * side)

## The Serpent posed along curves out of the ground, its head at the end of the first, looking at the hero.
func _serpent(gd: Garden) -> void:
	for k in S.serpent.size():
		var c := Curve3D.new(); c.bake_interval = 0.5; var P: Array = S.serpent[k].map(func(q): return o(q[0], q[1]) * Vector3(1, 0, 1) + Vector3(0, g(E0.x, E0.y).y + q[2], 0)); for i in P.size(): var tan: Vector3 = (P[mini(i + 1, P.size() - 1)] - P[maxi(i - 1, 0)]) * 0.17; c.add_point(P[i], -tan, tan)
		var L := c.get_baked_length(); var s := 0.0
		while s < L - (4.2 if k == 0 else 0.5):
			var at := c.sample_baked(s, true); _part(gd, "serpent_seg", at, c.sample_baked(minf(s + 0.4, L), true), 1.0); s += 3.0
		if k == 0: var at: Vector3 = P.back(); _part(gd, "serpent_head", at, o(0, 0, 2.0), 1.12)
## Things that move and that the rays must see move: [node, where in w.statics].
var movers: Array = []
func _mover(gd: Garden, m: String) -> void: var d := Mats.node(m); gd.add_child(d); movers.append([d, w.statics.size()]); w.statics.append([m, Transform3D.IDENTITY])
func _move(i: int, x: Transform3D) -> void: movers[i][0].transform = x; w.statics[movers[i][1]][1] = x
func _moving() -> void:
	var q: float = (t + 1.0) / (S.d + 1.0); if movers.is_empty(): return
	if S.has("slither"):   # the head goes first, the rest takes the same road
		var c := Curve3D.new(); c.bake_interval = 0.4; var P: Array = S.slither.map(func(v): return o(v[0], v[1]) * Vector3(1, 0, 1) + Vector3(0, g(E0.x, E0.y).y + v[2], 0)); for i in P.size(): var tan: Vector3 = (P[mini(i + 1, P.size() - 1)] - P[maxi(i - 1, 0)]) * 0.17; c.add_point(P[i], -tan, tan)
		var L := c.get_baked_length(); var head := L * lerpf(0.50, 1.0, 1.0 - pow(1.0 - clampf(q, 0.0, 1.0), 2.2)); var sway := Vector3(0, 0.5 * sin(t * 1.4), 0) + side3(0, 0.9 * sin(t * 0.9), 0)
		for i in movers.size():
			var s_ := head - (0.0 if i == 0 else 4.2 + (i - 1) * 3.0); var u := clampf(1.0 - (head - s_) / 26.0, 0.0, 1.0); var at := c.sample_baked(maxf(s_, 0.0), true) + sway * u; var to: Vector3 = c.sample_baked(minf(s_ + 0.5, L), true) + sway * u if s_ + 0.5 < L else at + (P[-1] - P[-2])
			if i == 0: to = at + at.direction_to(to).slerp(at.direction_to(o(0, 0, 2.0)), smoothstep(0.72, 0.93, head / L))   # it turns to look at you
			if s_ < 0.3: at.y -= 40.0; to.y -= 40.0
			var x := Transform3D(Basis.IDENTITY, at); if at.distance_to(to) > 0.05: x = x.looking_at(to, Vector3.UP)
			x.basis = x.basis.scaled(Vector3.ONE * (1.12 if i == 0 else 1.0)); _move(i, x)
		EntView.lids(movers[0][0], 0.12, 0.11 + maxf(0.0, t - 0.9) * 0.30)   # asleep until it sees you
	if S.has("wheels"):
		var P: Array = S.wheels.call(q); var x := Transform3D(Basis.IDENTITY, P[0]).looking_at(P[1], Vector3.UP); x.basis = x.basis * Basis(Vector3.BACK, 0.22 * sin(q * 3.0 - 0.6)); x.origin.y += 0.3 * sin(t * 2.6); var T := (t + 3.0)
		_move(0, x); _move(1, x * Transform3D(Basis(Vector3.RIGHT, T * 0.55), Vector3.ZERO)); _move(2, x * Transform3D(Basis(Vector3.UP, -T * 0.85), Vector3.ZERO))
	w.rt._rocks = {}; w.rt._key = []
func _part(gd: Garden, m: String, at: Vector3, to: Vector3, sc: float) -> void: var x := Transform3D(Basis.IDENTITY, at).looking_at(to, Vector3.UP); x.basis = x.basis.scaled(Vector3.ONE * sc); var d := Mats.node(m); d.transform = x; gd.add_child(d); w.statics.append([m, x])
## Along the long stream, metres from its spring, the bends rounded: soft is how far the eye cuts a corner.
func _wind(m: float, soft: float) -> Vector3:
	var a := Vector2.ZERO; var L := Stage.WINDS
	for k in 9:
		var left := maxf(m + (k - 4) * soft * 0.5, 0.0); var at := Vector2(L[0]) * 2.0 + Vector2.ONE
		for i in L.size() - 1:
			var to := Vector2(L[i + 1]) * 2.0 + Vector2.ONE; var d := at.distance_to(to); if left < d or i == L.size() - 2: at = at.move_toward(to, left); break
			left -= d; at = to
		a += at / 9.0
	return g(a.x, a.y)
var F := Vector2.ZERO   ## where the river is knee deep
func _vale() -> Dictionary: return {water = 0.10, near = Vector2(-4, 84), open = 30.0, trees = 700, clear = [[0.0, 0.0, 30.0]]}
func _ford_() -> Dictionary: return {water = 0.30, near = o2(0, 0), open = 12.0, trees = 620, clear = []}
func _ford_out() -> void:   # find it, then plant once more and leave room there
	_find_ford(); var eo: Dictionary = _ford_(); for i: int in 13: var c: Vector2 = F + SUN * (i - 6) * 1.7 + SIDE * 1.5; eo.clear.append([c.x, c.y, 5.5])
	eo.stand = [["lifetree", F.x - SUN.x * 74.0 + SIDE.x * 9.0, F.y - SUN.y * 74.0 + SIDE.y * 9.0, 0.4, 1.0], ["lifetree", F.x + SUN.x * 95.0 - SIDE.x * 30.0, F.y + SUN.y * 95.0 - SIDE.y * 30.0, 1.4, 0.9]]; for q in eo.stand: eo.clear.append([q[1], q[2], 32.0])
	w.garden.plant(w, o2(0, 0), eo)
func _find_ford() -> void:
	var low := 1e9; var lv: float = w.garden.level
	for i: int in range(-22, 23): for j: int in range(-22, 23):
		var q := E0 + Vector2(i, j) * 4.0; var off := 0.0; if absf(lv - g2(q).y - 0.42) > 0.25: continue
		for m in 9: off += absf(lv - g2(q + SUN * (m - 4) * 2.0).y - 0.42)
		off += q.distance_to(E0) * 0.004; if off < low: low = off; F = q
	print("FORD ", F, " ", low)
func _base() -> Dictionary: return {water = 0.10, near = Vector2(52, 44), open = 6.0, trees = 700, clear = [[0.0, 0.0, 58.0]], waste = [[-6.0, -6.0, 50.0, 7.0]]}
func _wrath() -> Dictionary: return {water = 0.0, near = RING, open = 9.0, trees = 260, grass = 9000, waste = [[RING.x, RING.y, 60.0, 30.0]]}
func _throne() -> Dictionary:
	var p := o2(0, 0); var q := o2(1.6, 3.4); var d := -SIDE - SUN * 0.10; return {water = 0.24, near = o2(5, 0), open = 13.0, trees = 420, clear = [[p.x, p.y, 1.7], [o2(-2.2, -0.6).x, o2(-2.2, -0.6).y, 1.5], [q.x, q.y, 1.4]], stand = [["throne", p.x, p.y, yaw_to(-SUN - SIDE * 0.55)], ["oldtree", q.x, q.y, atan2(d.y, -d.x), 0.95]]}
func _fall() -> Dictionary:
	var L := []; for i in 5: var p := o2(66 + (i % 2) * 14, -34 + i * 15); L.append(["organ", p.x, p.y, yaw_to(-SUN) + 0.25, 1.35])
	var b := o2(420, -90); var c := o2(78, 0); L.append(["babel", b.x, b.y, 0.0, 1.0])
	return {water = 0.22, near = o2(4, 0), open = 13.0, trees = 420, waste = [[c.x, c.y, 62.0, 14.0], [b.x, b.y, 150.0, 40.0]], stand = L, clear = [[c.x, c.y, 48.0]]}

func prepare(sim: Sim) -> void:
	s = sim; s.trust = false; n = str(a.trailer); S = shots()[n]; Mats.cloaks = int(a.get("cloaks", S.get("cloaks", 0))); fps = float(a.get("fps", 30)); Stage.rich(s); s.clock = S.clock
	if S.get("base"): Stage.base(s); Stage.belt(s, "belt2", Vector2i(-24, -40), Vector2i(-24, -38))
	if S.get("vale"): Stage.vale(s); for k in s.storage: s.storage[k] = 9e5
	if S.get("vale"): for i in 420: s.tick()   # until the goods have come all the way down
	if S.get("fleet"): Stage.harvesters(s, S.fleet)
	if S.has("setup"): S.setup.call()
	if S.get("fight"):
		for i in S.fight: _foe(RING + SUN * (3.0 + (i / 2) * 2.2) + SIDE * ([-1.0, 1.3, -2.8, 2.9, -0.4, 4.4][i]), ["raider", "duelist", "champion"][i % 3] if not S.get("close") else "duelist", i % 4 if not S.get("close") else 1)
	if S.has("eyes"): for i in 2: _foe(RING + SUN * (3.2 + i * 0.9) + SIDE * (-0.9 + i * 2.0), "duelist" if i else "raider", i + 1)
	if S.get("raid"): for i in 16: _foe(Vector2(118 + (i % 4) * 4.0, -20 + i * 2.2), ["raider", "gunner", "saboteur"][i % 3], i % 4)
	for i in S.get("people", 0) + S.get("run", 0): var p := s.join(i + 2, "crew%d" % i); crew.append(p); p.shield = false
func _foe(at_: Vector2, kind: String, house: int) -> void: var e := s.spawn("enemy", at_, kind); e.house = house; e.maxhp = 9e5; e.hp = 9e5
func dig(p: Vector2, yaw: float, digging := true) -> void: var e := s.spawn("harvester", p); e.yaw = yaw; e.driver = 77; e.dig = digging; e.maxhp = 9e5; e.hp = 9e5; tag.h0 = e
func fly(p: Vector2, yaw: float, k := "fly", up := 14.0) -> void: var e := s.spawn("thopter", p); e.yaw = yaw; e.driver = 77; e.y = s.terrain.height(p.x, p.y) + up; tag[k] = e
func worm(state: String, p: Vector2, yaw: float, k := "worm") -> void: var e := s.spawn_worm(p); e.pos = p; e.yaw = yaw; e.state = state; e.dist = -1.0; e.t = 0.0; tag[k] = e
func ev(k: String) -> Dictionary: return w.ents.view.get(tag[k].id, {}) if tag.has(k) else {}
func at(k: String) -> Vector3: var e := ev(k); return e.head if e.has("head") else (e.node.position if e.has("node") and e.node else g(tag[k].pos.x, tag[k].pos.y))
func hy(k: String) -> float: return ev(k).get("yaw", tag[k].yaw)
func hero_at() -> Vector3: return w.player.pos

func start() -> void:
	process_priority = 50   # after the world has moved everything, before the rays see it
	cam = w.player.cam; w.player.camera_owned = false; w.player.control = false; w.player.puppet = true; w.hud.visible = a.has("hud"); w.player.pos = Vector3(0, -80, 900); DirAccess.make_dir_recursive_absolute(a.out); t = -float(S.pre)
	if S.has("eden"): var gd := Garden.new(); w.add_child(gd); var eo: Dictionary = S.eden.call(); var cp: Vector3 = S.cam.call(0.0)[0] if S.has("cam") else g2(eo.near); eo.clear = eo.get("clear", []) + [[cp.x, cp.z, 3.2]]; gd.plant(w, eo.near, eo); if S.has("serpent"): _serpent(gd)
	if S.has("ford"): _ford_out()
	if S.has("slither"): _mover(w.get_child(w.get_child_count() - 1), "serpent_head"); for i in 14: _mover(w.get_child(w.get_child_count() - 1), "serpent_seg")
	if S.has("wheels"): for m in ["ophan_w", "ophan_a", "ophan_b"]: _mover(w.get_child(w.get_child_count() - 1), m)
	if S.has("eden"): w.rt._rocks = {}
	if is_instance_valid(Loading.now): Loading.now.queue_free()
	if a.has("open"): w.hud.cat = int(a.get("tab", "0")); w.hud.market_tab = w.hud.cat; w.hud.open(a.open)
	if a.has("bare"):
		for k in ["strength", "paint"]: w._pm.set_shader_parameter(k, 0.0)   # the picture before the brush, to tune post.gdshader on
	if S.has("wrath"): w.sky.mat.set_shader_parameter("wrath", S.wrath); w._pm.set_shader_parameter("wrath", S.wrath); w.aura.multimesh.mesh.material.set_shader_parameter("strength", 1.0 - 0.72 * S.wrath)
	if S.get("ride"): var e: Sim.Ent = tag.worm; e.state = "ride"; e.driver = 1; s.players[1].worm = e.id; w.player.worm = e.id
	if S.has("eyes") or S.has("stroll") or S.has("wade"): w.player.puppet = false; w.player.camera_owned = true; w.player.first_person = true; w.player._in = 1.0; w.player.weapon = 1 if S.has("eyes") else 0; cam.attributes = null; return
	cam.attributes = _dof(S.dof) if S.has("dof") else null; _aim()
func _dof(far: float) -> CameraAttributesPractical: var c := CameraAttributesPractical.new(); c.dof_blur_far_enabled = true; c.dof_blur_far_distance = far; c.dof_blur_far_transition = far * 2.5; c.dof_blur_amount = 0.05; return c
func _aim() -> void:
	var c: Array = S.cam.call(clampf(t / S.d, 0.0, 1.0)); cam.fov = c[2] * 0.82; cam.look_at_from_position(c[0], c[1])
	var h: float = S.get("hand", 0.0) * 0.0045; var u := t + 40.0; var kick := _kick()   # a hand never moves on one beat alone
	cam.rotate_object_local(Vector3.RIGHT, h * (sin(u * 1.7) + 0.6 * sin(u * 3.9 + 1.0) + 0.25 * sin(u * 9.1)) + kick * sin(u * 47.0)); cam.rotate_object_local(Vector3.UP, h * (sin(u * 1.3 + 2.0) + 0.6 * sin(u * 3.1) + 0.25 * sin(u * 8.3 + 4.0)) + kick * sin(u * 39.0 + 1.0)); cam.rotate_object_local(Vector3.BACK, h * 0.8 * sin(u * 1.1 + 5.0) + kick * 0.6 * sin(u * 31.0))
## The ground shakes while something that big breaks through it.
func _kick() -> float: return 0.011 * smoothstep(0.0, 0.25, wt()) * exp(-maxf(0.0, wt() - 0.5) * 1.1) * clampf(60.0 / maxf(20.0, cam.position.distance_to(at("worm"))), 0.4, 1.6) if tag.has("worm") and tag.worm.state == "emerge" else 0.0
func wt() -> float: return ev("worm").get("t", 0.0)
func once(k: String) -> bool: var r := not done.has(k); done[k] = true; return r

func tick(dt: float) -> void:
	if busy: return
	var real := dt / Engine.time_scale; Engine.time_scale = S.get("slow", 1.0); t += real; var p := w.player; w.hurt = 0.0
	if S.has("storm"): var q: float = S.storm.call(clampf(t / S.d, 0.0, 1.0)); s.storm = q; w.st.storm = q; w.sky.storm = q
	w.figs.gust = S.get("gust", 0.0)
	if S.has("walk"): var k: Array = S.walk; var dir: Vector2 = (k[1] - k[0]).normalized(); var q: Vector2 = k[0] + dir * k[2] * (t + S.pre); p.pos = g(q.x, q.y); p.body_yaw = yaw_to(dir); p.ground_speed = k[2]; p.anim = 1 << 5
	if S.has("vale"): w.builds.set_active(w.fac.machines.map(func(b): return b.id)); w.builds.sat = 1.0
	if S.has("ford") and not S.has("wade"): var q: Vector2 = F + SUN * (-5.0 + 0.95 * (t + S.pre)); p.pos = g2(q); p.body_yaw = yaw_to(SUN); p.ground_speed = 0.95; p.anim = 1 << 5
	if S.has("wade"): _wade()
	if hero.has("p"): p.pos = g(hero.p.x, hero.p.y, -0.09); p.body_yaw = hero.y; p.anim = hero.a
	if S.has("thin") and once("thin"):   # sand that falls off the worm, not a cloud that hides it
		for e: GPUParticles3D in w.fx._pool.worm: e.amount_ratio = S.thin; var m: ParticleProcessMaterial = e.process_material; m.gravity = Vector3(1.6, -9.0, 0.8)
		var wp: ParticleProcessMaterial = w.fx._pool.worm[0].process_material; wp.scale_min *= 0.55; wp.scale_max *= 0.55
	if S.has("thin") and ev("worm").has("dust"): ev("worm").dust.amount_ratio = 0.35
	if tag.has("worm") and tag.worm.state == "emerge" and t >= S.get("wait", -99.0) and once("burst"): w._fx("emerge", at("worm") * Vector3(1, 0, 1) + Vector3(0, g2(tag.worm.pos).y, 0), 0)
	if t < S.get("wait", -99.0): tag.worm.t = 0.0; if ev("worm").has("t"): ev("worm").t = 0.0
	if S.get("ride") and fmod(t + 9.0, 0.13) < dt and ev("worm").has("head"): var h := at("worm"); var b := Basis(Vector3.UP, hy("worm")); var k := 1.0 if fmod(t * 7.7 + 70.0, 2.0) < 1.0 else -1.0; var u := h + b * Vector3(k * 5.0, 0, -1.0); w.fx.burst("blast", g(u.x, u.z, 0.4))   # it ploughs
	if S.has("fight"): _fight(dt)
	if S.get("raid") and t > -0.2 and fmod(t + 5.0, 0.42) < dt: var k := fmod(t * 7.3 + 40.0, 6.0); w._fx("explode", g(96 + k * 3.2, 2 - fmod(k * 5.1, 9.0) * 1.6), 0)
	if S.get("raid"): p.pos = g(82, 8); p.body_yaw = -1.7; p.anim = Figures.AIM | (1 << 5)
	if S.get("blasts") and t > -1.5 and fmod(t + 5.0, 0.17) < real:   # small ones all over, now and then a big one
		var k := fmod(t * 5.7 + 60.0, 9.0); var u := g(-46.0 + fmod(k * 11.3, 20.0), -21.0 - fmod(k * 7.7, 24.0), 1.5 + fmod(k * 3.1, 7.0)); var big: bool = fmod(t + 5.0, 1.19) < 0.17
		for y in 4 if big else 1: w._fx("explode", u + Vector3(fmod(y * 1.7, 3.0) - 1.0, y * 2.6, fmod(y * 2.3, 3.0) - 1.0), 0)
	if S.has("go"): for k: String in tag: var e: Sim.Ent = tag[k]; if e.kind == "worm": e.state = "approach"; e.t = 0.0; e.target = e.pos + Vector2(-sin(e.yaw), -cos(e.yaw)) * 200.0; if not e.has_meta("from"): e.set_meta("from", e.pos)
	if S.has("go"): for k: String in tag: var e: Sim.Ent = tag[k]; if e.kind == "worm": e.pos = e.get_meta("from") + Vector2(-sin(e.yaw), -cos(e.yaw)) * S.go * (t + S.pre)   # straight on. The simulation would steer round rock
	if tag.has("drum"): tag.drum.timer = Data.DRUM_TIME
	if n == "dug": var e: Sim.Ent = tag.h0; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 2.2 * dt
	if S.has("away"): for k: String in tag: if tag[k] is Sim.Ent and tag[k].kind == "thopter": var e: Sim.Ent = tag[k]; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * S.away * dt; e.y += sin(t * 2.0 + e.id) * 0.6 * dt
	if n == "wings": var e: Sim.Ent = tag.fly; e.yaw += sin(t * 0.9) * 0.10 * dt; e.pos += Vector2(-sin(e.yaw), -cos(e.yaw)) * 30.0 * dt; var gh := s.terrain.height(e.pos.x - sin(e.yaw) * 14.0, e.pos.y - cos(e.yaw) * 14.0) + 11.0; e.y = lerpf(e.y, gh, dt * 1.1)
	if S.get("ride"): p.yaw = -1.45 + sin(t * 0.35) * 0.25; s.players[1].yaw = p.yaw; tag.worm.t = 0.0; p.pos = w.ents.seat(ev("worm")) if ev("worm").has("head") else p.pos
	w.player.trauma = 0.0
	for i in crew.size():
		var c: Sim.P = crew[i]
		c.stamp = s.time   # without one nobody is drawn
		if S.has("posed"): var q: Array = S.posed[i]; c.pos = g(q[0].x, q[0].y); c.yaw = q[1]; c.anim = q[2] << 5
		elif S.get("run"): var q: Vector2 = o2(9.0 + [0.0, 2.6, 1.2, -2.2, 3.8, 0.6, -0.8][i % 7], [-4.6, -2.9, -1.2, 0.2, 1.7, 3.2, 4.9][i % 7]) - SUN * (6.6 + (i % 3) * 0.35) * ((t + S.pre) * S.get("slow", 1.0)); c.pos = g(q.x, q.y); c.yaw = yaw_to(-SUN); c.anim = 1 << 5 if i % 2 else 0
		else: var k := i * 1.3; var q: Vector2 = Vector2(14 + i * 5.0, 22 + (i * 7) % 12) + Vector2.from_angle(k) * 1.6 * (t + S.pre); c.pos = g(q.x, q.y); c.yaw = atan2(-cos(k), -sin(k)); c.anim = 0
	if S.has("eyes"): _own_eyes()
	if S.has("stroll"): _stroll()
	if S.has("lapse"): var c: float = S.lapse.call(clampf(t / S.d, 0.0, 1.0)); s.clock = c; w.st.clock = c; w.sky.clock = c
func _process(_d: float) -> void:
	if busy: return
	if a.has("tell") and int(t * 24) % 12 == 0: var l: PackedFloat32Array = w.figs.nat.limbs(w.player.pos, 3.0); for i in range(30, mini(l.size(), 40), 5): print("%.2f hand %.2f over the water, foam %.2f, busy %d" % [t, l[i + 2] - w.garden.level, w.pool.nat.look(Vector3(l[i + 1], 0, l[i + 3])).w, w.pool.nat.busy()])
	for k in tag: var e := ev(k); if e.has("jaw") and e.state == "emerge": e.node.rotate_object_local(Vector3.FORWARD, PI * 0.25)   # one jaw on top. Two look like ears
	if S.has("swell") and not w.ents._waves.is_empty(): w.tv.mat.set_shader_parameter("wave", w.ents._waves.map(func(q): return Vector4(q.x, q.y, q.z, q.w * S.swell)))
	if S.has("go"): w.ents.worm_mm.visible = false; for k in tag: var e := ev(k); if e.has("node"): e.node.visible = false; e.node.position.y -= 90.0   # only what it does to the sand is seen
	if S.has("maw") and ev("worm").has("head") and wt() * float(S.has("wait")) >= S.maw[1]:   # mouth open
		EntView.lids(ev("worm").node, 1.0, t + 1.0)
		if tag.worm.state != "emerge": ev("worm").node.rotate_object_local(Vector3.FORWARD, PI * 0.25)
	if S.get("eaten"): _eaten()
	_moving()
	if not S.has("eyes") and not S.has("stroll") and not S.has("wade"): _aim()
	var total := int(S.d * fps); var probe := a.has("probe"); var marks := []; if probe: marks = Array(str(a.probe).split(",")).map(func(x): return int(x)) if str(a.probe) != "x" else [3, total / 2, total - 3]
	if probe: var due := false; for k: int in marks: due = due or (t * fps > k - float(a.get("lead", 16)) and t * fps < k + 2.0); get_viewport().disable_3d = not due; w.post.visible = due   # skip drawing between samples
	if not probe: get_viewport().disable_3d = t * fps < float(a.get("from", 0)) - 20.0   # the run-up is never seen
	if t < 0.0: return
	if probe and not f in marks or a.has("from") and f < int(a.from) or f > int(a.get("to", "99999")): f += 1; _end(total); return
	busy = true; await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image()
	if a.has("png"): im.save_png("%s/%04d.png" % [a.out, f])
	else: im.save_jpg("%s/%04d.jpg" % [a.out, f], 0.95)
	f += 1; busy = false; _end(total)
func _end(total: int) -> void: if f >= mini(total, int(a.get("to", "99999")) + 1): print("FILMED shot ", n, " frames ", f); get_tree().quit()
## The harvester goes up in the jaws, breaks and falls back.
func _eaten() -> void:
	var e := ev("h0"); if not e.has("node") or e.node == null: return
	var x := wt(); var lift := smoothstep(0.32, 1.35, x); var b := Basis(Vector3.UP, hy("h0")); var head := at("worm"); var from := g2(tag.h0.pos)
	var pos := from.lerp(head + Vector3(0, 3.5, 0), lift); if x > 2.3: pos.y -= 9.0 * pow(x - 2.3, 2.0); pos += side3(-1.0, 2.4, 0) * (x - 2.3) * 3.0
	pos.y = maxf(pos.y, from.y + 0.4); e.node.transform = Transform3D(b.rotated(Vector3(SIDE.y, 0, -SIDE.x), -0.75 * lift - maxf(0.0, x - 2.3) * 0.9).rotated(Vector3(SIDE.x, 0, SIDE.y), 0.35 * lift), pos)
	for k: float in [0.55, 1.15, 1.75, 2.35]: if x > k and once("boom%.2f" % k): w._fx("explode", pos + Vector3(sin(k * 9.0) * 3.0, 2.0, cos(k * 7.0) * 3.0), 0); w.fx.sparks(pos + Vector3(0, 3, 0), 40)
func _stroll() -> void:
	var p := w.player; var q: Vector2 = o2(-7.5, 0) + SUN * float(S.stroll) * (t + S.pre); p.pos = g2(q); p.yaw = yaw_to(SUN) + sin(t * 0.8 + 0.6) * 0.16; p.body_yaw = p.yaw; p.pitch = 0.07 + 0.03 * sin(t * 0.7); p.dead = false; p.ground_speed = S.stroll; s.players[1].pos = p.pos; p.anim = 1 << 5
## He kneels in the river, lifts water in both hands, stands up and looks at what is before him.
func _wade() -> void:
	var p := w.player; var up := smoothstep(2.7, 4.4, t); p.weapon = 0; p.pose = Figures.KNEEL if t < 2.9 else 0; p.sink = lerpf(0.80, 0.22, smoothstep(0.3, 1.9, t)) * (1.0 - up); p.pos = g2(F, -p.sink); p.yaw = yaw_to(-SUN) - 0.38 + 0.30 * up + sin(t * 0.8) * 0.05; p.body_yaw = p.yaw; p.pitch = lerpf(-1.10, 0.06, up); p.dead = false; p.ground_speed = 0.0; s.players[1].pos = p.pos
func _own_eyes() -> void:
	var p := w.player; p.pos = g2(RING); p.yaw = yaw_to(SUN) + sin(t * 1.3) * 0.05; p.body_yaw = p.yaw; p.pitch = -0.04; p.weapon = 1; p.dead = false; s.players[1].pos = p.pos; s.players[1].hp = 100.0
	var k := t; p.pose = (Figures.BLOCK if k < 0.55 else (Figures.LIGHT if k < 0.95 else (0 if k < 1.15 else (Figures.LIGHT if k < 1.55 else 0)))) | (1 << 5)
func _fight(dt: float) -> void:
	var p := w.player; p.pos = g2(RING); p.weapon = 1; p.body_yaw = yaw_to(SUN); p.yaw = p.body_yaw; var k: float = fposmod(t * S.get("slow", 1.0) + S.get("beat", 5.0), 1.55); var pose := Figures.BLOCK if k < 0.62 else (Figures.LIGHT if k < 0.95 else (Figures.HEAVY if k < 1.45 else 0)); p.anim = pose | (1 << 5)
	s.players[1].pos = p.pos; s.players[1].hp = 100.0; s.players[1].block = k < 0.62; s.players[1].yaw = p.yaw
	if k < dt: w._fx("parry", p.pos + side3(1.1, 0.1, 0.2), 0)
	if k > 1.10 and k < 1.10 + dt: var h := p.pos + side3(1.7, 0.1, 1.2); w.fx.sparks(h, 16); w.fx.flash(h, Color(0.4, 0.65, 1.0), 3.0, 7.0, 0.2)
