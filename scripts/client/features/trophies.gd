extends Feature
## The trophies in the home. The rules are in scripts/sim/parts/trophies.gd. The veils move by themselves, see case 36 of `clockwork` in surf.gdshaderinc.
## Here the antlers show the second weapon of whoever stands near, and the anvil rings when something is made at a carpenter's shop.

const NEAR := 8.0                 ## metres from the antlers
const HOOKS := [3.02, 2.62, 2.22]   ## metres up: one weapon on each, across the way, see `trophy_antlers` in tools/blender/trophies.py
var _hung := {}                   ## weapon -> its MultiMesh, made when first shown
var _made := -1; var _t := 0.0; var rung := 0   ## _made: how much had been made when last looked. rung: how often the anvil has sounded

func _weapons() -> Array: return Data.WEAPONS.keys()
func _of(n: String) -> MultiMeshInstance3D:
	if not _hung.has(n): var m := Mats.multi(Figures.arm_mesh(n), HOOKS.size()); add_child(m); _hung[n] = m
	return _hung[n]
func warm(stand: Node3D) -> void:
	for n: String in _weapons(): var m := Mats.multi(Figures.arm_mesh(n), 1); m.multimesh.visible_instance_count = 1; m.multimesh.set_instance_custom_data(0, Color(1, 0, 0, 0)); stand.add_child(m)
## [weapon, tier] of what those near `at` carry in their second place.
func near(at: Vector3) -> Array:
	var out := []; var arms = w.feature("arms")
	for who: int in w.ents.people:
		var p: Dictionary = w.ents.people[who]
		if not p.has("at") or w.hidden(who) or (p.at as Vector3).distance_to(at) > NEAR: continue
		var n: String = arms.held(who, 1); if n != "" and out.size() < HOOKS.size(): out.append([n, arms.tier(who, n)])
	return out
func _hang() -> void:
	var l: Array = []; var door: Array = w.fac.of("trophy_antlers"); var b: Factory.B = door[0] if door else null
	if b and b.data.has("xf"): l = near((b.data.xf as Transform3D).origin)
	for n: String in _hung: _hung[n].multimesh.visible_instance_count = 0
	for i in l.size():
		var mm := _of(l[i][0]).multimesh; var k := mm.visible_instance_count
		# the weapon points to -z from its grip: laid across, and moved so that its middle is in the middle
		var box := mm.mesh.get_aabb(); var across := Basis(Vector3.UP, PI * 0.5); var mid := across * box.get_center()
		mm.set_instance_transform(k, (b.data.xf as Transform3D) * Transform3D(across, Vector3(-mid.x, HOOKS[i], 0.34)))
		mm.set_instance_custom_data(k, Color(l[i][1], 0, 0, 0)); mm.visible_instance_count = k + 1
## How much has been made at a shop by everybody: gear, weapons and their tiers, and what was made to set into them.
func made() -> int:
	var n := 0; var gear: Dictionary = w.st.get("gear", {}); for who in gear: n += gear[who].size()
	var rows: Dictionary = w.feature("arms").rows
	for who in rows:
		var r: Variant = rows[who]; if not r is Dictionary or not r.has("own"): continue
		for k in r.own: n += int(r.own[k][0])
		for i in r.get("have", []): if not Data.IMBUE.get(i, {}).get("won", false): n += 1
	return n
func step(dt: float) -> void:
	_t -= dt; if _t > 0.0: return
	_t = 0.25; _hang()
	var now := made(); var anvils: Array = w.fac.of("trophy_anvil")
	if _made >= 0 and now > _made and anvils and anvils[0].data.has("xf"):
		var at: Vector3 = (anvils[0].data.xf as Transform3D).origin + Vector3.UP * 1.4; rung += 1
		Sfx.play("clang", at, 1.0, 0.72); w.fx.sparks(at, 24)
	_made = now
