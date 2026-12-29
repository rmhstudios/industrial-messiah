extends SceneTree
## Hosts the save "Rough" as somebody who plays alone, lets it rain on it and prints whether it does and what was said. Used by saves.sh. Saves nothing itself.
var _said := []
func _process(_d: float) -> bool:
	var net := root.get_node("Net"); var no: String = net.host({save = "Rough"}, false); if no != "": print("RAIN no host: ", no); return true
	var s: Sim = net.sim; s.emit = _heard; s.finished = true; s.rules.plagues = false; s.players[1].pos = s.terrain.at(s.parts.flood.table()); s.request(1, "rain", []); s.request(1, "vote", ["rain", 0]); s.tick()
	print("RAIN %d %s, saved as %s, %s" % [s.parts.flood.phase, "; ".join(_said), s.save_name, Saves.list().map(func(q): return q.name)]); root.get_node("Settings").temp = true; net.saver.release(); return true
func _heard(m: String, d: Variant, _p := 0) -> void: if m == "toast": _said.append(d[0])
