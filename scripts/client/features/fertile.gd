extends Feature
## Fertile land as you see it: the grades on the map, and in words at a manna spire. The rules are in scripts/sim/parts/fertile.gd,
## the numbers are `Data.FERTILE`. Which fields a house holds is the only thing the host has to tell, the rest is made from the seed.

const D := Data.FERTILE
const TINT := 0.3   ## how much of the circle of a full field lies over its grades, see `HUD._draw_map`: the legend shows them so
var _held: Array = []   ## fields held, as the host said last
static var _lit := false  ## the map shows how fertile the fields are
var _map: ImageTexture; var _old := true; var _switch: UI.Switch; var _names: HBoxContainer

func warm(_stand: Node3D) -> void: _picture()
func state(d: Dictionary) -> void:
	var held: Array = d.get("held", []); if held == _held: return
	_held = held.duplicate(); _old = true
	for e in Data.ERGS.size(): w.spice.set_held(e, e in _held)

# ---------------------------------------------------------------- in words
## What digging at `at` yields now, as the name of its grade.
func _says(at: Vector2) -> String: return "%s ground" % D.grades[Fertile.grade(w.spice.fat_at(at))].name
func word(b: Factory.B) -> String: return _says(b.center()) if b.type == "derrick" else ""
func ghost_word(type: String, at: Vector2) -> String: return _says(at) if type == "derrick" and w.spice.erg_at(at) >= 0 else ""

# ---------------------------------------------------------------- the map
## In the row of the land, which is asked before this. While this layer shows, its names stand where those of the land do.
func map_side(_v: VBoxContainer) -> void:
	var r: HBoxContainer = w.feature("land").legend; r.add_child(UI.gap()); r.add_child(UI.label("Fertility", 13, UI.DIM))
	_names = UI.h(6); r.add_child(_names); _switch = UI.toggle(_lit, _turn); r.add_child(_switch); _show_names()
	for i in D.grades.size(): var c := ColorRect.new(); c.color = UI.SOILS[i].lerp(UI.SPICE, TINT); c.custom_minimum_size = Vector2(12, 12); c.size_flags_vertical = Control.SIZE_SHRINK_CENTER; _names.add_child(c); _names.add_child(UI.label(D.grades[i].name, 13, UI.DIM)); _names.add_child(UI.gap())
## The same without a hand, for staged pictures and for the other layer to put this one out.
func light(on: bool) -> void:
	_turn(on); if is_instance_valid(_switch): _switch.on = on; _switch.k = float(on); _switch.queue_redraw()
func _turn(on: bool) -> void:
	_lit = on; _show_names()
	if on: w.feature("land").light(false)
func _show_names() -> void:
	if is_instance_valid(_names): _names.visible = _lit; w.feature("land").keys.visible = not _lit
func on_map(m: Control, to_map: Callable, k: float) -> void:
	if _lit and _old: _picture()
	if _lit and _map: m.draw_texture_rect(_map, Rect2(to_map.call(Vector2(-1024, -1024)), Vector2.ONE * 2048.0 * k), false)
func _picture() -> void:
	_old = false; var from := PackedFloat32Array(D.grades.map(func(g): return g.from))
	var im := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, w.spice.nat.fat_rgba(from, PackedColorArray(UI.SOILS)))
	if _map: _map.update(im)
	else: _map = ImageTexture.create_from_image(im)
