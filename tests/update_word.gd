extends Node
## Chooses the word in the menu as soon as it is there. tests/update.sh puts it into an exported game by an override.cfg beside it.
func _process(_dt: float) -> void:
	var m = get_tree().current_scene; var u = m.update if m else null
	if u and u.state == "ready": set_process(false); u.restart()
