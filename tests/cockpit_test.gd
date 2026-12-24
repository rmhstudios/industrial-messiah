extends Node
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)

## The seat of every machine: view inside and outside remembered apart, the eye goes with the hull, smoothly and alike at any frame rate, and the hull gets its missing piece back.
class Bench:   # as much of the world and the player as a cockpit asks for
	var ents = self; var hud = self; var fx = self; var sky = self; var spice = self; var nat = self; var terrain = self; var view := {}; var _dust := {}
	var vehicle := 0; var overview := false; var dead := false; var puppet := false; var yaw := 0.0; var pitch := -0.1; var trauma := 0.0; var cam := Camera3D.new(); var _fov := 70.0; var vspd := 0.0; var vpos := Vector2.ZERO; var vyaw := 0.0; var helm := Vector3.ZERO; var dig := false; var first_person := false; var _in := 0.0; var _eye := Vector3.ZERO
	func _harv(_e) -> Dictionary: return {cap = 600.0}
	func sun_dir() -> Vector3: return Vector3(0.0, -0.2, -1.0).normalized()
	func rich_at(_p: Vector2) -> float: return 0.5
	func my_stat() -> Array: return [0, 0, 0, 0, 0, 0, 70.0]
	func height(_x: float, _z: float) -> float: return 0.0
func test_cockpit() -> void:
	var conf = Settings; conf.temp = true; var kept := [conf.v.cab, conf.v.eyes, conf.v.shake]; var pl := Player.new(); conf.v.cab = true; conf.v.eyes = true; pl.first_person = true
	pl.vehicle = 7; pl.see(false); ok(not conf.v.cab and conf.v.eyes and pl.first_person and not pl.seeing(), "outside in a vehicle, still own eyes on foot"); pl.vehicle = 0; ok(pl.seeing(), "on foot it is as it was"); pl.see(false); pl.vehicle = 7; pl.see(true); ok(conf.v.cab and not conf.v.eyes and not pl.first_person, "and the other way round"); pl.free()
	var b := Bench.new(); add_child(b.cam); for k in ["soft", "thin", "smoke", "spice"]: b._dust[k] = ShaderMaterial.new()
	var c := Cockpit.new(); c.w = b; c.p = b; add_child(c); conf.v.shake = 1.0; var id := 0
	for k: String in Cockpit.CABS:
		var ends := []; id += 1
		for fps in [20, 60, 60.5]:   # 60.5: frames of uneven length
			var n: Node3D = Mats.node(k); var hull: MeshInstance3D = n.get_node("body"); var e := {id = id, kind = "harvester" if k in ["harvester", "behemoth", "leviathan"] else k, sub = k if Data.GIANTS.has(k) else "", node = n, hp = 0.8, hopper = 300.0, pos = Vector2.ZERO}
			if k == "airlifter": n = Lifter.new(); hull.owner = null; n.body = hull.get_parent(); e.node = n; n.add_child(hull.get_parent()); e.hopper = 0.0; e.dock = 0.0
			add_child(n); b.view = {id: e}; b.vehicle = id; b.yaw = 0.0; b.trauma = 0.0; var t := 0.0; var bad := 0; var last := Vector3.ZERO; var was := Vector3.ZERO; var worst := 0.0; var off := 0.0; 
			var i := 0
			while t < 4.0 - 0.001:
				var dt: float = 1.0 / fps if fps != 60.5 else [0.008, 0.025, 0.016, 0.017][i % 4]; dt = minf(dt, 4.0 - t); t += dt; i += 1; var s := smoothstep(0.3, 1.5, t); b.vspd = 12.0 * s; b.helm = Vector3(sin(t), s, 0.2); b.trauma = maxf(0.0, 0.5 - t) if t < 0.5 else 0.0; b.dig = t > 2.0
				var h := t - dt; s = smoothstep(0.3, 1.5, h)   # hulls stand where the frame before put them
				n.transform = Transform3D(Basis.from_euler(Vector3(sin(h * 1.3) * 0.08, h * 0.3 * s, sin(h) * 0.10)), Vector3(0, 40, 0) + Vector3(0, 0, -1) * 6.0 * maxf(0.0, h - 0.9) * s); b.vyaw = n.rotation.y; if not c.look(dt): bad += 1; continue
				var at: Vector3 = n.global_transform.orthonormalized().affine_inverse() * c.eye.origin; if not c.eye.is_finite() or not b.cam.global_transform.is_finite(): bad += 1
				var seat: Vector3 = Cockpit.CABS[k].at + Cockpit.CABS[k].eye; off = maxf(off, at.distance_to(seat)); var v := (at - was) / dt; if i > 2: worst = maxf(worst, (v - last).length()); 
				last = v; was = at
				for m in c._cab.get_children(): if not m.transform.is_finite(): bad += 1
				for m in c._hands.values(): if not m.transform.is_finite() or m.position.distance_to(Cockpit.CABS[k].eye) > 1.2: bad += 1
			ok(bad == 0, "%s at %s fps: view and controls stay whole, hands in reach (%d bad)" % [k, fps, bad]); ok(off < 0.16 and worst < 0.35, "%s at %s fps: the head stays within %.3f m of its place, no jerk over %.2f m/s" % [k, fps, off, worst]); ends.append([n.global_transform.orthonormalized().affine_inverse() * c.eye, c._x.speed.x, c._x.steer.x])
			if fps == 60:
				var t0 := Time.get_ticks_usec(); for q in 300: c.look(0.0166)
				print("    %s: %.0f us a frame" % [k, (Time.get_ticks_usec() - t0) / 300.0])
			ok(hull.get_surface_override_material(0) != null and c._cab.visible, "%s: the hull makes room" % k); conf.v.cab = false; ok(not c.look(0.016) and hull.get_surface_override_material(0) == null and not c._cab.visible and not c._lamp.visible, "%s: and is whole from outside" % k); conf.v.cab = true; n.free()
		for q in [1, 2]: ok(ends[0][0].origin.distance_to(ends[q][0].origin) < 0.03 and ends[0][0].basis.z.angle_to(ends[q][0].basis.z) < 0.02 and absf(ends[0][1] - ends[q][1]) < 0.03 and absf(ends[0][2] - ends[q][2]) < 0.06, "%s: the same end at any frame rate %s" % [k, [ends[0], ends[q]]])
	conf.v.shake = 0.0; b.vehicle = 0; c.look(0.1); ok(not c.on, "nobody drives: no cockpit"); c.free(); b.cam.free(); conf.v.cab = kept[0]; conf.v.eyes = kept[1]; conf.v.shake = kept[2]
