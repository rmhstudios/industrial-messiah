class_name Chart extends RefCounted
## What part of the garden, or of the caverns, the large map shows, and which way it is turned. Places are in metres, points in pixels of the map.

const SIDE := 600.0                ## at zoom 1 it shows the settled square (Data.SQUARE)
const NEAR := 8.0
const ALL := Data.SQUARE / Data.WORLD   ## the zoom that shows the whole land
const FAR := 0.7                   ## so much farther still when turned: its corners need room as well
const ME := 3.0                    ## at least this close when asked where you are
const FIRM := 5.0                  ## a press that moves farther than this many pixels pulls the map and presses nothing
var mid := Vector2.ZERO; var full: float = Data.WORLD; var land: float = Data.SQUARE   ## the square it shows, the garden or the caverns beside it: its middle, its width, and how much of that zoom 1 shows
var at := Vector2.ZERO; var zoom := 1.0
var yaw := 0.0: set = _turn        ## 0: north is up
var with_me := false               ## you stay in its middle until somebody moves it
var _from := Vector2.INF; var pulled := false   ## where the button went down, or INF, and has the map moved since

func _turn(x: float) -> void: yaw = x; fit()
func scale() -> float: return SIDE / land * zoom
func spot(p: Vector2) -> Vector2: return ((p - at) * scale()).rotated(yaw) + Vector2(SIDE, SIDE) * 0.5
func place(px: Vector2) -> Vector2: return (px - Vector2(SIDE, SIDE) * 0.5).rotated(-yaw) / scale() + at
## Another land from now on, all of it at first. first: how wide the part is that it shows at zoom 1, if not all.
func over(r: Rect2, first := 0.0) -> void:
	if r.get_center() != mid or r.size.x != full: mid = r.get_center(); full = r.size.x; land = first if first > 0.0 else full; whole(mid)
## All of what it shows at first, or as much around you if you are farther out.
func whole(me := mid) -> void: at = me if maxf(absf(me.x - mid.x), absf(me.y - mid.y)) > land * 0.5 else mid; zoom = 1.0; with_me = false; drop(); fit()
## North up it never shows what lies outside. Turned it has to, or nobody could look into a corner.
func fit() -> void:
	var all := land / full; zoom = clampf(zoom, all if yaw == 0.0 else all * FAR, NEAR); var h := maxf(0.0, full * 0.5 - land * 0.5 / zoom * (1.0 if yaw == 0.0 else 0.5)); at = at.clamp(mid - Vector2(h, h), mid + Vector2(h, h))
## The place under `px` stays there.
func closer(by: float, px := Vector2(SIDE, SIDE) * 0.5) -> void:
	var p := place(px); zoom *= by; fit(); if not with_me: at += p - place(px); fit()
## The view goes so many pixels to the right and down, however the map is turned.
func move(d: Vector2) -> void: with_me = false; at += d.rotated(-yaw) / scale(); fit()
func find(p: Vector2) -> void: with_me = true; zoom = maxf(zoom, ME); at = p; fit()

# ---------------------------------------------------------------- a button held on it
func take(px: Vector2) -> void: _from = px; pulled = false
func held() -> bool: return _from.is_finite()
func pull(px: Vector2) -> void:
	if not pulled and px.distance_to(_from) <= FIRM: return
	pulled = true; move(_from - px); _from = px
## True: it was a press and not a pull.
func drop() -> bool: var was := held() and not pulled; _from = Vector2.INF; pulled = false; return was

## Draw in metres from here on, until `done`. For what lies on the ground and turns with it. `to_map` as `Feature.on_map` gets it.
static func ground(m: Control, to_map: Callable, k: float) -> void: var o: Vector2 = to_map.call(Vector2.ZERO); m.draw_set_transform(o, (to_map.call(Vector2(Data.SQUARE, 0)) - o).angle(), Vector2.ONE * k)
static func done(m: Control) -> void: m.draw_set_transform(Vector2.ZERO)
## A picture of the settled square.
static func sheet(m: Control, to_map: Callable, k: float, t: Texture2D) -> void: ground(m, to_map, k); m.draw_texture_rect(t, Rect2(-Data.SQUARE * 0.5, -Data.SQUARE * 0.5, Data.SQUARE, Data.SQUARE), false); done(m)

## Points north, whichever way the map lies.
class Needle extends Control:
	var chart: Chart
	func _draw() -> void:
		draw_set_transform(size * 0.5, chart.yaw)
		for q in [[-1.0, UI.BAD], [1.0, UI.BONE]]: draw_colored_polygon(PackedVector2Array([Vector2(0, 11.0 * q[0]), Vector2(4.5, 0), Vector2(-4.5, 0)]), q[1])
