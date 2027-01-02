extends SceneTree
## Hosts the save "Rough" twice as somebody who plays alone and closes the window: where the world can be saved, and where it cannot. Used by saves.sh.
var _said := []
func _process(_d: float) -> bool:
	var net := root.get_node("Net"); root.get_node("Settings").temp = false; var good := Saves.dir
	var no: String = net.host({save = "Rough"}, false); if no != "": print("CLOSE no host: ", no); return true
	print("CLOSE saved and ends" if net._may_close() and net.sim == null else "CLOSE stays")
	no = net.host({save = "Rough"}, false); if no != "": print("CLOSE no host: ", no); return true
	var f := FileAccess.open("user://wall", FileAccess.WRITE); f.close(); net.sim.emit = _heard; Saves.dir = "user://wall/"
	var first: bool = net._may_close(); print("CLOSE ", "ends" if first or net.sim == null else "stays", ", ", "; ".join(_said)); print("CLOSE then ", "ends" if net._may_close() and net.sim == null else "stays")
	Saves.dir = good; root.get_node("Settings").temp = true; return true
func _heard(m: String, d: Variant, _t := 0) -> void: if m == "toast": _said.append(d[0])
