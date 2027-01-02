class_name AreaFrame extends Node3D
## A frame around tiles, drawn over the ground from where the button went down to where the pointer is, and a plate that says what is in it.
## Tablets are carved with it, and whole areas taken down.

var w: World
var side := 0               ## tiles it may be wide and deep, 0: as far as the pointer goes
var drawn := false          ## the button is down
var rect := Rect2i()
var _from := Vector2i.ZERO; var _m := StandardMaterial3D.new(); var _high := 0.0; var plate: PanelContainer; var words: Label; var more: GridContainer   ## more: hidden, for what a feature adds under the words

func _init(world: World, most := 0) -> void: w = world; side = most
func _ready() -> void:
	_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _m.no_depth_test = true; var box := BoxMesh.new(); box.material = _m
	for i in 4: var m := MeshInstance3D.new(); m.mesh = box; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)
	visible = false; plate = UI.tag(Vector4(14, 6, 14, 7)); plate.mouse_filter = Control.MOUSE_FILTER_IGNORE; words = UI.label("", UI.NOTE, UI.BONE, "num", 600); more = UI.grid(6, 8); var v := UI.v(4); v.add_child(words); v.add_child(more); plate.add_child(v); more.visible = false; plate.visible = false; w.hud.anchor(plate, 0, 0, Vector2.ZERO, Vector2.ZERO)
## False: the pointer is on nothing within reach.
func begin() -> bool:
	if not w.player.builder.cursor.is_finite(): return false
	_from = Factory.tile(w.player.builder.cursor); drawn = true; rect = Rect2i(); return true
func away() -> void: visible = false; plate.visible = false; drawn = false; rect = Rect2i()
## Every frame. True: it lies around something else now, and `show_as` has to be told what that is.
func follow() -> bool:
	var c := w.player.builder.cursor; if not c.is_finite() and not drawn: visible = false; return false
	var new := false
	if c.is_finite():
		var to := Factory.tile(c); var a := _from if drawn else to; if side: var far := Vector2i.ONE * (side - 1); to = a + (to - a).clamp(-far, far)
		var r := Rect2i(a.min(to), (to - a).abs() + Vector2i.ONE); new = r != rect; rect = r
	visible = true; plate.visible = drawn; if drawn and not new: pin()
	return new
func show_as(t: String, col: Color, bad := false) -> void:
	var a := Vector2(rect.position) * 2.0; var s := Vector2(rect.size) * 2.0; _high = -1e9; var n := rect.size.clamp(Vector2i.ONE, Vector2i.ONE * 32); for y in n.y + 1: for x in n.x + 1: _high = maxf(_high, w.terrain.height(a.x + s.x * x / n.x, a.y + s.y * y / n.y))
	_high += 0.15; _m.albedo_color = col; words.text = t; words.add_theme_color_override("font_color", UI.BAD if bad else UI.BONE)
	for i in 4: var along := i < 2; var m: Node3D = get_child(i); m.scale = Vector3(s.x + 0.3 if along else 0.3, 0.08, 0.3 if along else s.y - 0.3); m.position = Vector3(a.x + (s.x * 0.5 if along else s.x * (i - 2)), _high, a.y + (s.y * i if along else s.y * 0.5))
	if drawn: pin()
## With frame generation the view turns in every frame, the world does not: what hangs on a place in it follows the view.
func _process(_dt: float) -> void: if plate.is_visible_in_tree() and w.between and not w.between.fresh: pin()
func pin() -> void:
	var cam := w.player.cam; var top := Vector3.ZERO; var d := -1.0   # on the side away from you, where it hides nothing
	for q in [Vector2(0.5, 0), Vector2(0.5, 1), Vector2(0, 0.5), Vector2(1, 0.5)]: var e: Vector2 = (Vector2(rect.position) + Vector2(rect.size) * q) * 2.0; var o := Vector3(e.x, _high + 1.0, e.y); var far := o.distance_squared_to(cam.global_position); if far > d: d = far; top = o
	plate.reset_size(); plate.position = (cam.unproject_position(top) - plate.size * Vector2(0.5, 1.0)).clamp(Vector2.ZERO, w.hud.root.size - plate.size)
