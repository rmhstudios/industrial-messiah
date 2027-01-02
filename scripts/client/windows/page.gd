class_name Page
extends RefCounted
## One window of the HUD. `hud.WINDOWS` lists them, and the hud makes one of each when it is ready, so what a page keeps
## in its variables lasts as long as the world. The window itself is made anew by `draw`, see `hud._rebuild`: its frame,
## its title row (`hud._head`), its scrolling and its rows made over several frames are the hud's. A page must not keep
## a lambda of its own in a variable, or neither is ever let go.

const Hud := preload("res://scripts/client/hud.gd")

var hud: Hud ## null where a page is used without one, see settings.gd
var w: World
var id := "" ## its row in `hud.WINDOWS`


## How big the window is. Asked after `draw`.
func size() -> Vector2:
	return Vector2(1040, 640)


## Fills the window, title row included. What changes goes into `hud.live`.
func draw(_c: Control) -> void:
	pass


## Whatever, when it changes, makes a window that is kept be made anew.
func key() -> String:
	return ""


## Which of the windows that are kept this is: one for each of its tabs.
func slot() -> String:
	return id + "0"


## Not "": the window leads back, and "back" or "done" says how its button reads.
func back() -> String:
	return ""


## True: the window is kept when it is closed, and shown again if `key` is as it was.
func keeps() -> bool:
	return false


## A row of buttons of one size: [text, what it does].
static func _buttons(list: Array, text_size := UI.TEXT, tall := 44) -> HBoxContainer:
	var r := UI.h(12)
	for q in list:
		var b := UI.button(q[0], q[1], false, text_size)
		b.custom_minimum_size.y = tall
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(b)
	return r
