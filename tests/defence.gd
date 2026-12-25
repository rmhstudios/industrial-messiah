extends SceneTree
## Raids on a base nobody is at. Prints how many buildings fall, by rank and by what guards the place.
## tests/defence.sh [all] [verses of the Psalm of Shelter]. Without `all` it only checks the promises: bare bases suffer, a handful of turrets holds
## the first raid, eight the middle of the game, and turrets with watchmen hold the end of it without a loss.
const WAYS := [[0, 0], [2, 0], [4, 0], [8, 0], [12, 0], [16, 0], [24, 0], [8, 2], [12, 4]]
const PROMISES := [[3, [0, 0], 5, 40], [3, [2, 0], 0, 0], [7, [8, 0], 0, 3], [15, [12, 4], 0, 1]]   ## rank, guards, buildings lost: at least, at most
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var verses := 0; for x in a: if x.is_valid_int(): verses = int(x)
	var bad := false
	if not "all" in a:
		for q in PROMISES: var r := several(q[0], q[1], verses); var good: bool = r[0] >= q[2] and r[0] <= q[3]; bad = bad or not good; print("  %s rank %d, %d turrets, %d barracks: %.1f buildings lost, %d %% of raids broken" % ["ok  " if good else "FAIL", q[0], q[1][0], q[1][1], r[0], r[1]])
		quit(1 if bad else 0); return
	print("rank  size   turrets+barracks: buildings lost of 52 and the defences, share of raids broken")
	for rank in [3, 5, 7, 9, 11, 13, 15]:
		var line := "%4d %5.1f  " % [rank, Data.raid_size(rank)]
		for q in WAYS:
			if q[1] and rank < 7: line += "%14s" % "-"; continue
			var r := several(rank, q, verses); line += "%6s%4.0f %3d%%" % ["%d+%d:" % q, r[0], r[1]]
		print(line)
	quit()
func several(rank: int, q: Array, verses: int) -> Array:
	var lost := 0.0; var won := 0; const N := 4
	for i in N: var r := raid(rank, q, i, verses); lost += r[0]; won += r[1]
	return [lost / N, won * 100 / N]

func raid(rank: int, q: Array, i: int, verses: int) -> Array:
	var s := Sim.new(5 + i); s.old_hub(); for k in Data.ITEMS: s.storage[k] = 5000
	for t in Data.TECHS: if Data.TECHS[t].level <= rank: s.techs[t] = true
	if verses: s.psalms.shelter = verses
	s.spice.nat.extracted = Data.PROPHECIES[rank].pct * s.spice.reserve * 1.001; s.level = rank; s.raids_won = 1 if rank > 3 else 0; s.rogue_t = 1e9; s.storm_t = 1e9; s.raid_t = 1e9; s.join(1, "A"); s.players[1].pos = s.terrain.at(Vector2(700, 700))
	var c := s.home(); var put := 0; var before := []
	for r in q[0]: var v := c + Vector2.from_angle(TAU * r / q[0] + 0.2) * 34.0; before.append(_near("turret", s, v))
	for r in q[1]: var v := c + Vector2.from_angle(TAU * r / q[1] + 0.6) * 26.0; before.append(_near("barracks", s, v))
	for r in 12: _near("turbine", s, c + Vector2.from_angle(TAU * r / 12) * 14.0)
	for k in 200: if put < 40: if _near("smelter", s, c + Vector2.from_angle(k * 2.4) * (15.0 + 1.1 * sqrt(k) * 1.6), 0) != null: put += 1
	for k in 40: s.tick()
	var had := s.fac.all.size(); s.start_raid(i % 4); s.raid.t = 1.0; var won0 := s.raids_won
	for k in 5000: s.tick(); if s.raid.is_empty(): break
	return [had - s.fac.all.size(), int(s.raids_won > won0)]
func _near(type: String, s: Sim, v: Vector2, tries := 24) -> Factory.B:
	for k in tries + 1: var t := Factory.tile(Vector3(v.x, 0, v.y) + Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * sqrt(k) * 1.5); if s.fac.can_place(type, t) == "": return s.fac.add(type, t, 0)
	return null
