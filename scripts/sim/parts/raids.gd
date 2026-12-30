class_name Raids extends Part
## How a raid on the base goes from the first word of it to the last raider. Which house comes, and when, is decided by the part `wrath`.
## `Sim.raid` is the raid that is on: {house, state: "warn" or "fight", t: seconds of it, ang, budget, lost, n: how many are left, band, share, ...}.

## How raiders fight, by number in `Ent.way`, as native/src/foes.rs knows them.
## plain: whoever is near, else the nearest building. wall: slowly and side by side, bulwarks and eyes first. hunt: people, however far, buildings only if there
## is nobody. shoot: keeps its distance, goes back from whoever comes near. sap: machines, and nobody on the way.
const WAYS := ["plain", "wall", "hunt", "shoot", "sap"]

func start(house: int, scale: float) -> void:
	if not s.raid.is_empty(): return
	if house < 0: house = s.parts.wrath.angriest()
	var ang := s.rng.randf() * TAU
	s.raid = {house = house, state = "warn", t = 45.0, ang = ang, budget = size() * scale * s.parts.wrath.might(house), lost = 0, n = 0, band = 0, share = s.parts.wrath.sent(house, scale > 1.0)}
	s.toast("%s approaches. \"%s\"" % [Data.HOUSES[house].name, Data.HOUSES[house].motto], "raid"); s.fx("horn", Vector3.ZERO); s.happen("raid", "", [house])
func size() -> float: return Data.raid_size(s.level) * float(s.crew_def().raid) * s.difficulty * (0.7 + 0.3 * maxi(1, s.players.size()) / float(s.crew_def().players))
## Once a second.
func pace() -> void:
	var w: Wrath = s.parts.wrath; s.raid_t = maxf(0.0, s.raid_t - s.mod("raids")); var r := s.raid
	if r.is_empty():
		if s.great and s.mod("raids") > 0.0: s.great = false; start(s.rng.randi_range(0, 3), 2.2); return
		var h := w.due(); if h >= 0: start(h, 1.0)
		return
	r.t -= 1.0; r.n = w.of_band(r.get("band", 0)).size() if r.get("band", 0) else 0
	if r.state == "warn" and r.t <= 0.0:
		r.band = w.muster("raid", r.house, Vector2.from_angle(r.ang) * 215.0, r.budget); if r.band == 0: r.t = 1.0; return   # as many as can be are awake already
		r.state = "fight"; r.t = 420.0; r.more = true
	elif r.state == "fight":
		if r.get("more", false) and (r.n == 0 or r.t <= 420.0 - Data.WRATH.wave): r.more = false; r.n += w.wave()
		if r.n == 0: end(true)
		elif r.t <= 0.0: end(false)
func end(won: bool) -> void:
	var r := s.raid; if r.is_empty(): return
	if won:
		s.raids_won += 1; var g: float = r.budget * (27.0 + s.level * s.level * 21.0) * lerpf(1.0, s.cost_mul(), 0.5) * r.get("share", 1.0); s.credits += g; s.toast("Raid broken. Salvage worth %s talents%s" % [Data.fmt(g), ". Watching eyes hold the base while you are away" if s.raids_won == 1 and s.fac.machines.all(func(b): return b.kind != "turret") else ""], "good"); s._obj("raid", 1)
		if r.lost == 0: s.ach("raid_clean")
		if s.raids_won >= 25: s.ach("raids_25")
	s.parts.wrath.drop(r.get("band", 0)); s.raid = {}; s.happen("raid_won" if won else "raid_lost")
## A fighter of a house that is your ally, 10 times a second. `Sim._guard` calls it for a guard with a band.
func ally(e: Sim.Ent, _dt: float) -> void: s.ents.erase(e.id)
