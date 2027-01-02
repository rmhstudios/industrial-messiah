class_name PlayerCamera
extends RefCounted
## Where the camera goes in a frame.

var player: Player
var eye := Vector3(0, 1.66, 0)
var _roll := 0.0
var wyaw := 0.0
var sit := 0.0
var _ride_y := 0.0
var _out := Vector3.ZERO
var _far := 0.0
var _cam_y := 0.0
var _tilt := 0.0
var _low := 0.0 ## 1: you lie there as a body, seen from above, below the words in the middle
var slip := Vector3.ZERO
var _shoulder := 0.55
## 1: behind a diver, below the surface. -1: under water. Which side it goes to
var _sinks := 0.0


func _init(body: Player) -> void:
	player = body


func update(dt: float) -> void:
	player.trauma = maxf(0.0, player.trauma - dt * 0.9)
	player.sky.step(dt)
	if player.cab.look(dt):
		player.view.rest = player.view.fov
		return
	# at once
	var seconds := Time.get_ticks_msec() * 0.001
	var roll := 0.0
	var kick := 0.0
	var want := player.view.inside()
	var lies: bool = player.dead and player.w.feature("lazarus").mine()
	player.view.own_blend = move_toward(player.view.own_blend, float(want), dt * (1.7 if _low > 0.0 else 3.2))
	_low = move_toward(_low, float(lies), dt * 1.7)
	sit = 0.0 if player.vehicle or player.overview else move_toward(sit, float(player.worm != 0), dt * 0.9)
	var eyes_now := want and player.view.only_eyes()
	if eyes_now:
		player.view.own_blend = 1.0
		sit = 0.0
		player.view.glass_blend = 0.0
	var own_part := smoothstep(0.0, 1.0, player.view.own_blend)
	var own_basis := Basis.from_euler(Vector3(player.pitch, player.yaw, 0))
	var at := Vector3.ZERO
	var look := own_basis
	slip *= exp(-dt * 11.0)
	if own_part < 1.0:
		var big: bool = Data.GIANTS.has(player.w.ents.view.get(player.vehicle, {}).get("sub", ""))
		var foc := (
				(player.focus if player.focus.is_finite() else player.pos)
				+ slip
				+ (
						Vector3.UP
						* (
								1.10 if player.anim & 31 == Figures.SLIDE or player.tools.mime == Figures.REST
								else 1.58 if player.on >= 0
								else 0.6
						)
				)
		)
		var distance := player.view.dist
		var side := _over_shoulder(dt, own_basis.x)
		var py := player.pitch
		var yw := player.yaw
		if player.vehicle and player.w.ents.view.has(player.vehicle):
			foc = player.pos + Vector3.UP * (5.0 if player.vy == 0.0 else 2.6)
			distance = (
					maxf(15.0, player.view.dist * 3.2)
					* (Data.GIANTS[player.w.ents.view[player.vehicle].sub].half.y * 0.122 if big else 1.0)
			)
			foc.y += 9.0 if big else 0.0
			_far = move_toward(
					_far,
					1.0 if (
							big and player.w.ents.high(player.w.ents.view[player.vehicle]) > 3.0
							or (
									player.w.ents.view[player.vehicle].get("wait", 0.0) > 0.0
									and player.w.ents.view[player.vehicle].x < 1.5
							)
					)
					else 0.0,
					dt * 0.35
			)
			distance *= 1.0 + 0.45 * smoothstep(0.0, 1.0, _far)
			foc.y += 9.0 * smoothstep(0.0, 1.0, _far) * float(big)
			if player.w.ents.view.get(player.vehicle, {}).get("kind", "") == "airlifter":
				distance *= 4.4
				foc.y += 17.0
		if player.vehicle and Data.BIRDS.has(player.w.ents.view.get(player.vehicle, {}).get("kind", "")):
			var bird_view: Vector2 = Flyer.BIRDS[player.w.ents.view[player.vehicle].kind].view
			foc.y += bird_view.y - 2.6
			distance *= bird_view.x
		if player.vehicle and player.w.ents.view.get(player.vehicle, {}).get("kind", "") == "boat":
			foc.y -= 1.0
			distance *= 0.62
		if player.vehicle:
			side = 0.0
		# low behind the rider's shoulder, dragged along by the animal, with its whole back ahead. Comes and goes gently
		elif player.worm or sit > 0.01:
			var blend := smoothstep(0.0, 1.0, sit)
			var g: float = maxf(1.0, EntView.girth(player.w.ents.view.get(player.worm, {}).get("sub", "")))
			if player.worm == 0:
				wyaw = lerp_angle(wyaw, player.yaw, 1.0 - exp(-dt * 6.0))
			wyaw = lerp_angle(wyaw, player.yaw, 1.0 - exp(-dt * 5.0))
			yw = lerp_angle(player.yaw, wyaw + sin(seconds * 0.23) * 0.05, blend)
			py = lerpf(player.pitch, clampf(player.pitch * 0.8 - 0.04 + sin(seconds * 0.31) * 0.015, -0.9, 0.45), blend)
			foc = player.pos + Vector3.UP * lerpf(1.58, 2.3 * g, blend)
			distance = lerpf(player.view.dist, clampf(player.view.dist * 1.9, 6.0, 44.0) * g, blend)
			side = lerpf(0.55, (1.9 + sin(seconds * 0.17) * 0.4) * g, blend)
			roll = clampf(angle_difference(player.vyaw, player.yaw) * -0.13, -0.15, 0.15) * blend
			kick = 9.0 * blend
		elif player.overview and not player.sky.on():
			foc = player.pos + Vector3.UP * 2.0
			distance = maxf(26.0, player.view.dist)
			side = 0.0
			py = minf(player.pitch, -0.75)
		if _low > 0.0:
			var blend := smoothstep(0.0, 1.0, _low)
			distance = lerpf(distance, 7.0, blend)
			side *= 1.0 - blend
			py = lerpf(py, minf(py, -0.9), blend)
			foc.y = lerpf(foc.y, minf(foc.y, player.pos.y + 0.6), blend)
		look = Basis.from_euler(Vector3(py, yw, 0))
		_cam_y = (
				foc.y if absf(_cam_y - foc.y) > 6.0
				else lerpf(_cam_y, foc.y, 1.0 - exp(-dt * (16.0 if not player.worm else 5.0)))
		)
		foc.y = _cam_y
		var tilt := 0.0
		var tied := player.sight.tied()
		# a wall behind you: rise and look down over your head, never from inside it
		if (
				not player.vehicle
				and not player.worm
				and not player.overview
				and player.builder.build == ""
				and not player.builder.removing
		):
			var most := -1.0
			for rise in [0.0, 0.25, 0.5, 0.75, 1.0, 1.25]:
				var q0 := maxf(py - rise, -1.45)
				var back := Basis.from_euler(Vector3(q0, yw, 0)).z
				var free := player.sight.free_way(foc + look.x * side, back, distance, tied)
				if free > most:
					most = free
					tilt = py - q0
				if free >= 1.7:
					break
		_tilt = lerpf(_tilt, tilt, 1.0 - exp(-dt * 10.0))
		look = Basis.from_euler(Vector3(py - _tilt, yw, 0))
		at = foc + look.x * side + look.y * 2.4 * smoothstep(0.0, 1.0, _low)
		player.sight.pivot = at
		player.sight.ease_back(player.sight.free_way(at, look.z, distance, tied), dt)
		_sinks = move_toward(_sinks, float(player.gait.dived() and at.y < player.swim.water(at) - 0.3), dt * 3.0)
		# from above the surface hides whoever dives
		if _sinks > 0.0 and look.z.y > 0.01:
			player.sight.stand_off = lerpf(
					player.sight.stand_off,
					clampf((maxf(player.swim.water(at), -1e6) - 0.3 - at.y) / look.z.y, 0.0, player.sight.stand_off),
					smoothstep(0.0, 1.0, _sinks)
			)
		at += look.z * player.sight.stand_off
		# out of the hide without a jolt, and never inside it
		_out = (
				_out.lerp(
						player.w.ents.worms.clear(at, lerpf(4.0, 1.6, sit)) - at if player.worm else Vector3.ZERO,
						1.0 - exp(-dt * 9.0)
				) if player.worm or sit > 0.01
				else Vector3.ZERO
		)
		at += _out
		if player.worm:
			at = player.w.ents.worms.clear(at, 0.7)
		at.y = maxf(at.y, player.sight.dry(at) + 0.4)
		if tied:
			at = KeepWalls.eye(player.w.terrain, player.pos + Vector3.UP * 1.58, at)
		# where the cliff bends behind you
		var off := minf(absf(_shoulder - 0.55) * 4.0, 1.0)
		if off > 0.01 and player.on == 0:
			var face: Vector4 = player.w.terrain.nat.face(at.x, at.z)
			at += Vector3(face.x, face.y, face.z) * maxf(0.45 - (at.y - face.w) * face.y, 0.0) * off
	if (player.view.glass or player.view.glass_blend > 0.0) and not eyes_now:
		player.view.glass_blend = move_toward(player.view.glass_blend, float(player.view.glass != null), dt * 1.8)
		if player.view.glass:
			var ey: Array = (
					player
					.view
					.glass
					.eye(
							player.pos,
							player.body_yaw + PI + player.view.glass.turned(),
							1.2
							+ (
									0.28
									* player.sight.free_steps(
											player.pos + Vector3.UP * 1.5,
											Basis(Vector3.UP, player.body_yaw + PI + player.view.glass.turned()).z,
											0.28
									)
							)
					)
			)
			player.view.pane = ey
		var g := smoothstep(0.0, 1.0, player.view.glass_blend)
		at = at.lerp(player.view.pane[0].origin, g)
		look = look.slerp(player.view.pane[0].basis, g)
		at.y = maxf(at.y, player.sight.dry(at) + 0.3)
	if own_part > 0.0: # the head of your own body, with most of the bobbing taken out
		var fig: int = player.w.me().get("fig", -1)
		var neck: Vector3 = player.w.figs.nat.neck(fig) if fig >= 0 else Vector3.UP * 1.58
		# over yourself, not round and round
		if player.tumbling:
			neck = Vector3.UP * 1.85
		# with the head up, or there is only the back of whoever carries you, or your own chest
		elif player.anim & 31 in [Figures.CARRIED, Figures.FLOAT]:
			neck.y = maxf(neck.y, 0.12 if player.on < 0 else 0.42)
		# low over the ground
		elif player.anim & 31 == Figures.SLIDE:
			neck = Vector3(clampf(neck.x, -0.4, 0.4), clampf(neck.y, 0.6, 0.95), clampf(neck.z, -0.4, 0.4))
		elif absf(neck.x) + absf(neck.z) > 1.2 or neck.y < 0.3 or neck.y > 2.2:
			neck = Vector3.UP * 1.55
		# the head leans back from the rock, so that the hands are seen
		if player.clings():
			neck -= player.fwd() * 0.17
		eye = NativeFigures.head(eye, neck, dt)
		var root := (
				player.focus if (
						not eyes_now
						and player.focus.is_finite()
						and Vector2(player.focus.x - player.pos.x, player.focus.z - player.pos.z).length() < 0.1
				)
				else player.pos
		)
		var own := root + eye + Vector3.UP * 0.125 + player.fwd() * (0.13 + 0.15 * smoothstep(0.35, 1.2, -player.pitch))
		own.y = (
				own.y if player.within
				else maxf(own.y, maxf(player.w.terrain.height(own.x, own.z), player.w.fac.water - 0.07) + 0.25)
		)
		# the animal goes up and down faster than a stomach likes
		if player.worm:
			_ride_y = own.y if absf(_ride_y - own.y) > 2.0 else lerpf(_ride_y, own.y, 1.0 - exp(-dt * 18.0))
			own.y = _ride_y
		at = own if own_part >= 1.0 else at.lerp(own, own_part)
		look = own_basis if own_part >= 1.0 else look.slerp(own_basis, own_part)
	else:
		eye = Vector3.UP * 1.55
	if player.sky.up > 0.0:
		var g := smoothstep(0.0, 1.0, player.sky.up)
		at = at.lerp(player.sky.last, g)
		look = look.slerp(player.sky.look, g)
	at.y += player.sight.sway(dt) * (1.0 - own_part)
	at.y = player.sight.beside_top(at, dt)
	_roll = lerpf(_roll, roll, 1.0 - exp(-dt * (4.0 + player.w.tempo.heat() * 14.0)))
	var sh: float = player.trauma * player.trauma * Settings.v.shake
	roll += player.w.tempo.heat() * 0.045 * player.blade.lean * Settings.v.shake
	var q := (
			Vector3(sin(seconds * 41.0) * 0.03, sin(seconds * 37.0 + 2.0) * 0.03, sin(seconds * 29.0) * 0.04)
			* sh
			* (0.6 if want else 1.0)
	)
	player.cam.near = 0.035 if own_part > 0.5 else 0.08
	var lean := Vector3(0, 0, _roll + player.sight.bank.x * (1.0 - own_part))
	player.cam.global_transform = Transform3D(look * Basis.from_euler(q + lean), at)
	if player.view.glass_blend > 0.0:
		player.cam.fov = lerpf(player.view.fov, player.view.pane[1], smoothstep(0.0, 1.0, player.view.glass_blend))
		player.cam.near = player.view.pane[2] if player.view.glass_blend >= 1.0 else 0.05
		player.view.rest = 0.0
		return
	player.view.rest = player.view.fov
	player.cam.fov = lerpf(
			player.cam.fov,
			player.view.fov + kick - player.w.tempo.heat() * 9.0 * Settings.v.shake
			+ (0.0 if want else 18.0) * (1.0 - exp(-maxf(player.ground_speed - 5.0, 0.0) / 15.0))
			+ (minf(absf(player.vspd), 62.0) * 0.35 if player.vehicle else 0.0),
			1.0 - exp(-dt * 5.0)
	)
	player.cam.far = Settings.v.view * 1.6 + 400.0


## Metres the eye stands to the right behind you: over the shoulder that is not at a wall or a steep ramp.
func _over_shoulder(dt: float, right: Vector3) -> float:
	var normal := player.sight.leans_off() if player.stands() and not player.grounded else Vector3.ZERO
	var by := normal.dot(right)
	_shoulder = lerpf(_shoulder, 0.8 * signf(by) if absf(by) > 0.3 else 0.55, 1.0 - exp(-dt * 12.0))
	return _shoulder
