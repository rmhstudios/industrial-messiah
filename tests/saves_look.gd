extends SceneTree
## Prints whether the save "Rough" can be opened as it is, its time and how many copies it has, and the name in the settings. Used by saves.sh.
func _process(_d: float) -> bool:
	var r := Saves.open("Rough"); print("LOOK %s %d copies %d name %s" % ["good" if r.has("sim") and r.note == "" else "bad", int(r.sim.time) if r.has("sim") else -1, Saves.copies("Rough").size(), root.get_node("Settings").profile.name])
	return true
