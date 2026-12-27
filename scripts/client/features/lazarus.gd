extends Feature
## Bodies that wait for a friend. The rules are in scripts/sim/parts/lazarus.gd.

func on(m: String, d: Variant) -> bool:
	if m == "laid" and d[0] == w.my_id and w.player.on == 0: w.player.pos = d[1]   # beside what you drove, on the ground
	return m in ["laid", "risen"]
