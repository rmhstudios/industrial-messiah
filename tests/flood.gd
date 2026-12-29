extends SceneTree
## Opens every save and says what is in it. Used by flood.sh. Saves nothing itself.
func _init() -> void:
	for q in Saves.list():
		var r := Saves.open(q.name); if r.has("error"): print("SAVE %s|bad: %s" % [q.name, r.error]); continue
		var s: Sim = r.sim; print("SAVE %s|%d|%d|%d|%s|%d|%d" % [q.name, s.planet, s.seed, s.fac.all.size(), s.covenant, s.parts.flood.phase, s.parts.flood.rows.size()])
	quit()
