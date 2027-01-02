class_name PlayerGhosts
extends RefCounted
## The plan as it is seen before it stands, and the arrows along the way below.

var player: Player
var ghost_mat := ShaderMaterial.new()
var pieces: Array = []
var arrows_below: MultiMeshInstance3D
var kit_rot := -1


func _init(body: Player) -> void:
	player = body


## What the plan in your hand is drawn with.
func make() -> void:
	ghost_mat.shader = load("res://shaders/ghost.gdshader")
	arrows_below = _arrows(80)
	player.w.add_child(arrows_below)


## The same for foundations and roofs, which fill a field, for walls, which make a line, and for a whole room.
func draw_room() -> void:
	var def: Dictionary = Data.BUILDINGS[player.builder.build]
	var cost: Dictionary = player.w.build_cost(player.builder.build)
	var count := 1
	if def.kind == "kit":
		player.builder.path = [[player.builder.tile_at(player.builder.cursor), player.builder.rot]]
		player.builder.why = player.w.fac.can_place(player.builder.build, player.builder.path[0][0], player.builder.rot)
		cost = player.w.fac.kit_cost(player.builder.path[0][0], player.builder.rot, player.w.mod("build_cost"))
		if kit_rot != player.builder.rot or pieces.size() != 1:
			for piece in pieces:
				piece.queue_free()
			var all := Node3D.new()
			player.w.add_child(all)
			pieces = [all]
			kit_rot = player.builder.rot
			for part in Factory.kit(Vector2i.ZERO, player.builder.rot):
				var piece := Mats.node(part[0])
				piece.transform = player.w.builds.piece_at(part[0], part[1], part[2], 0.0)
				all.add_child(piece)
				for mesh in piece.find_children("*", "MeshInstance3D", true, false):
					mesh.material_override = ghost_mat
					mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pieces[0].visible = true
		pieces[0].position = Vector3(
				player.builder.path[0][0].x * 2.0,
				player.w.fac.level_for("floor", player.builder.path[0][0], 0) + 0.02,
				player.builder.path[0][0].y * 2.0
		)
	else:
		var tile := player.builder.tile_at(player.builder.cursor)
		var turned_to := 0
		if def.layer == 2:
			var edge := player.builder.wall_at(player.builder.cursor)
			if edge.is_empty():
				return
		if def.layer == 2:
			turned_to = player.builder.wall_at(player.builder.cursor)[1]
		if player.builder.drag.x == 9999:
			player.builder.line_side = turned_to
			player.builder.rot = turned_to
			player.builder.path = [[tile, turned_to]]
		elif def.layer == 2:
			var drawn := tile - player.builder.drag
			var length := drawn.y if turned_to == 0 else drawn.x
			for i in mini(absi(length), 39) + 1:
				var along := Vector2i(0, i * signi(length)) if turned_to == 0 else Vector2i(i * signi(length), 0)
				player.builder.path.append([player.builder.drag + along, turned_to])
		else:
			for y in mini(absi(tile.y - player.builder.drag.y), 8) + 1:
				for x in mini(absi(tile.x - player.builder.drag.x), 8) + 1:
					(
							player
							.builder
							.path
							.append(
									[
										player.builder.drag
										+ Vector2i(
												x * signi(tile.x - player.builder.drag.x),
												y * signi(tile.y - player.builder.drag.y)
										),
										0,
									]
							)
					)
		var free := (
				player
				.builder
				.path
				.filter(
						func(
								part
						): return not player.w.fac.shell.has(Factory.key(player.builder.build, part[0], part[1]))
				)
		)
		if free:
			player.builder.path = free
		player.builder.why = player.line.unfit()
		count = player.builder.path.size()
		while pieces.size() < player.builder.path.size():
			var piece := Mats.node(player.builder.build)
			player.w.add_child(piece)
			pieces.append(piece)
			for mesh in piece.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override = ghost_mat
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in pieces.size():
			pieces[i].visible = i < player.builder.path.size()
			if i < player.builder.path.size():
				pieces[i].transform = (
						player
						.w
						.builds
						.piece_at(player.builder.build, player.builder.path[i][0], player.builder.path[i][1])
						.translated(Vector3.UP * 0.02)
				)
	if player.builder.why == "":
		player.builder.why = player.w.cant_afford(cost, count)
	tint()


func tint() -> void:
	Hues.ghost(ghost_mat, "free" if player.builder.why == "" else "stuck")
	ghost_mat.set_shader_parameter("body", 0.6 if player.decked() else 0.0)


## Track as it will lie: each tile bends towards the next one of the line and towards what is there already.
func draw_track() -> void:
	var plan := {}
	for piece in player.builder.path:
		plan[piece[0]] = true
	while pieces.size() > player.builder.path.size() and pieces.size() > 80:
		pieces.pop_back().queue_free()
	for i in mini(player.builder.path.size(), 80):
		var tile: Vector2i = player.builder.path[i][0]
		var has: Array = Factory.DIRS.map(
				func(direction):
					var there: Vector2i = tile + direction
					return plan.has(there) or player.w.fac.rails.has_rail(there.x, there.y),
		)
		var piece := Factory.track_shape(has)
		var shape: String = BuildView.TRACKS[piece.x]
		if i >= pieces.size():
			pieces.append(null)
		var shown: Node3D = pieces[i]
		if shown == null or shown.get_meta("shape", "") != shape:
			if shown:
				shown.queue_free()
			shown = Mats.node(shape)
			shown.set_meta("shape", shape)
			player.w.add_child(shown)
			pieces[i] = shown
			if player.builder.build == "beacon":
				var post := Mats.node("beacon")
				post.name = "post"
				shown.add_child(post)
			for mesh in shown.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override = ghost_mat
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shown.visible = true
		shown.transform = (player.w.builds.track_at(tile, piece.x, piece.y)[0] as Transform3D).translated(
				Vector3.UP * 0.03
		)
		if player.builder.build == "beacon":
			shown.get_node("post").position = BuildView.POST[piece.x]
	for i in range(player.builder.path.size(), pieces.size()):
		pieces[i].visible = false


static func _arrows(count: int) -> MultiMeshInstance3D:
	var arrows := Mats.multi(Mats.model("arrow")[0].mesh, count, false)
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/dive.gdshader")
	arrows.material_override = material
	arrows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return arrows


## So that they are drawn once before they are needed, see Warm.
static func rehearse(stand: Node3D) -> void:
	var arrows := _arrows(1)
	arrows.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3.ZERO))
	arrows.multimesh.visible_instance_count = 1
	stand.add_child(arrows)


## Arrows along the way below, seen through whatever stands there.
func show_dive() -> void:
	var mm := arrows_below.multimesh
	var arrow: Transform3D = Mats.model("arrow")[0].xf
	mm.visible_instance_count = mini(player.builder.under.size(), mm.instance_count)
	for i in mm.visible_instance_count:
		var centre: Vector2 = (Vector2(player.builder.under[i][0]) + Vector2(0.5, 0.5)) * Data.TILE
		mm.set_instance_transform(
				i,
				Transform3D(
						Basis(Vector3.UP, BuildView.yaw(player.builder.under[i][1])).scaled(Vector3.ONE * 1.4),
						Vector3(centre.x, player.w.terrain.height(centre.x, centre.y) + 0.6, centre.y)
				)
				* arrow
		)


func draw() -> void:
	player.builder.path = []
	player.builder.why = ""
	player.line.no_dive = ""
	player.builder.under = []
	if not player.builder.cursor.is_finite():
		for piece in pieces:
			piece.visible = false
	if not player.builder.cursor.is_finite():
		player.builder.why = "Too far away"
		return
	if Data.BUILDINGS[player.builder.build].kind in ["shell", "kit"]:
		draw_room()
		return
	var tile := player.builder.tile_at(player.builder.cursor)
	if player.builder.drag.x != 9999 and Data.BUILDINGS[player.builder.build].size == 1 and player.builder.drag != tile:
		var at_tile := player.builder.drag
		var dx := signi(tile.x - at_tile.x)
		var dz := signi(tile.y - at_tile.y)
		var xfirst := absi(tile.x - at_tile.x) >= absi(tile.y - at_tile.y)
		var steps := 0
		while at_tile != tile and steps < 80:
			steps += 1
			var step := Vector2i(dx, 0) if (xfirst and at_tile.x != tile.x) or at_tile.y == tile.y else Vector2i(0, dz)
			(
					player
					.builder
					.path
					.append(
							[
								at_tile,
								Factory.DIRS.find(step) if player.builder.build.begins_with("belt")
								else player.builder.rot,
							]
					)
			)
			at_tile += step
		player.builder.path.append([tile, player.builder.path.back()[1]])
		player.builder.rot = player.builder.path.back()[1]
		player.line.join_ends()
		player.line.dive()
	else:
		player.builder.path = [[tile, player.builder.rot]]
	var rails: bool = Data.BUILDINGS[player.builder.build].kind in Factory.RAILS
	if rails:
		draw_track()
	if not rails:
		for i in mini(player.builder.path.size(), 80):
			var shape: String = "tunnel" if player.builder.path[i].size() > 2 else player.builder.build
			if i < pieces.size() and pieces[i].get_meta("shape", shape) == shape:
				continue
			var piece := Mats.node(shape)
			piece.set_meta("shape", shape)
			player.w.add_child(piece)
			if i < pieces.size():
				pieces[i].queue_free()
				pieces[i] = piece
			else:
				pieces.append(piece)
			if Data.BUILDINGS[shape].kind in Factory.LOGISTICS and shape != "splitter":
				var at_tile := Mats.node("arrow")
				at_tile.position.y = 0.62
				piece.add_child(at_tile)
			for mesh in piece.find_children("*", "MeshInstance3D", true, false):
				mesh.material_override = ghost_mat
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.builder.why = (
			player.line.blocked() if Data.BUILDINGS[player.builder.build].size == 1
			else player.w.fac.can_place(player.builder.build, player.builder.path[0][0], player.builder.rot)
	)
	# over track that is there it goes on for nothing
	if player.builder.why == "":
		player.builder.why = player.w.cant_afford(
				player.w.outlay(
						player.builder.build,
						player
						.w
						.feature("trowel")
						.line_cost(
								player.builder.build,
								player.builder.path if player.builder.build != "track"
								else player
								.builder
								.path
								.filter(
										func(part): return not player.w.fac.rails.has_rail(part[0].x, part[0].y)
								)
						)
				)
		)
	tint()
	if rails:
		return
	for i in pieces.size():
		var piece: Node3D = pieces[i]
		var seen := piece.visible
		piece.visible = i < player.builder.path.size()
		if not piece.visible:
			continue
		var size: int = Data.BUILDINGS[player.builder.build].size
		var t2: Vector2i = player.builder.path[i][0]
		var centre := (Vector2(t2) + Vector2(size, size) * 0.5) * 2.0
		var to := Transform3D(
				Basis(Vector3.UP, BuildView.yaw(player.builder.path[i][1])),
				Vector3(centre.x, player.w.builds.base_y(player.builder.build, t2) + 0.03, centre.y)
		)
		if seen and player.builder.path.size() == 1:
			BuildView.glide(piece, to, player.get_process_delta_time())
		else:
			piece.transform = to
