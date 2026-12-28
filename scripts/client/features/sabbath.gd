extends Feature
## The day of rest: its light and sound, how long it still lasts, and for how many days its blessing does. The rules are in scripts/sim/parts/sabbath.gd.

const DAWN := 8.0         ## seconds until the light has turned to gold, and back
var rest := 0.0           ## seconds, 0 on any working day
var days := 0             ## until the blessing ends
var plate := UI.Plate.new(Vector4(20, 7, 24, 8), {cut = Vector4(16, 0, 0, 16)}); var _left := UI.label("", 16, UI.BONE, "body", 600); var _new := true

func _ready() -> void:
	var h := UI.h(9); plate.add_child(h); h.add_child(UI.icon("blessing", 28.0)); h.add_child(_left); plate.size_flags_horizontal = Control.SIZE_SHRINK_END; plate.visible = false
	plate.mouse_filter = Control.MOUSE_FILTER_PASS; plate.tooltip_text = "Machines %d %% faster" % Sabbath.faster(); w.hud.right.add_child(plate)

func state(d: Dictionary) -> void:
	var was := rest > 0.0; rest = d.get("rest", 0.0); days = d.get("days", 0); var now := rest > 0.0; w.builds.belt_view.hush(now)
	plate.visible = days > 0; _left.text = "%d day%s" % [days, "" if days == 1 else "s"]
	if _new: w.sky.gold = float(now)   # whoever comes in the middle of it finds it so
	elif now and not was: w.hud.big("The seventh day", "All works stand still for %d minutes" % ceili(rest / 60.0), UI.SPICE, 4.0, false, "rest")
	elif was and not now: w.hud.toast("And they were refreshed. Machines run %d %% faster until the next seventh day." % Sabbath.faster() if days > 0 else "They went back to work", "good" if days > 0 else "info")
	_new = false
func step(dt: float) -> void:
	w.sky.gold = move_toward(w.sky.gold, float(rest > 0.0), dt / DAWN)
	if plate.visible: plate.modulate.a = 0.0 if w.hud.hint_box.visible and plate.get_global_rect().intersects(w.hud.hint_box.get_global_rect()) else 1.0   # a large interface on a small screen has no room for all
## The plate as it will hang there, for a moment behind the cover.
func warm(_stand: Node3D) -> void:
	plate.visible = true; for i in 4: await get_tree().process_frame
	plate.visible = days > 0
