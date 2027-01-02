class_name PlayerLine
extends RefCounted
## A line of pieces as drawn: how its ends join what stands there, where it goes under it, and why it cannot be.

var player: Player
var no_dive := "" ## why the stream cannot go under what is in its way


func _init(body: Player) -> void:
	player = body


func taken(tile: Vector2i) -> bool:
	var building: Factory.B = player.w.fac.at(tile)
	return (
			building != null
			and not Factory.beltlike(building)
			and not (building.kind in Factory.RAILS and Data.BUILDINGS[player.builder.build].kind in Factory.RAILS)
	)


## A line may be drawn from machine to machine: the parts on top of them fall away. If it ends beside a machine, it
## turns into it.
func join_ends() -> void:
	var from: Factory.B = player.w.fac.at(player.builder.path[0][0])
	var to: Factory.B = player.w.fac.at(player.builder.path[-1][0])
	while player.builder.path.size() > 1 and taken(player.builder.path[0][0]):
		player.builder.path.pop_front()
	while player.builder.path.size() > 1 and taken(player.builder.path[-1][0]):
		player.builder.path.pop_back()
	# ending on another line joins it from the side instead of cutting it
	if player.builder.path.size() > 1 and player.builder.build.begins_with("belt"):
		var last_b: Factory.B = player.w.fac.at(player.builder.path[-1][0])
		var direction: Vector2i = player.builder.path[-1][0] - player.builder.path[-2][0]
		if (
				last_b
				and last_b.kind == "belt"
				and Factory.DIRS[last_b.rot].x * direction.x + Factory.DIRS[last_b.rot].y * direction.y == 0
		):
			player.builder.path.pop_back()
			player.builder.path[-1][1] = Factory.DIRS.find(direction)
			return
	if not player.builder.build.begins_with("belt") or to and taken(to.pos):
		return
	var last: Array = player.builder.path[-1]
	if player.w.fac.at(last[0] + Factory.DIRS[last[1]]):
		return
	for i in 4:
		var building: Factory.B = player.w.fac.at(last[0] + Factory.DIRS[i])
		if (
				building
				and building != from
				and not Factory.beltlike(building)
				and i != (int(last[1]) + 2) % 4
				and building.kind in ["hub", "crafter", "grower", "crate", "seller", "burner"]
		):
			last[1] = i
			player.builder.rot = i
			return


## start: also whether the tile it begins on leads somewhere else. That is a warning: whoever draws from there wants
## it to turn.
func blocked(start := true) -> String:
	# tracks go on over tracks
	if Data.BUILDINGS[player.builder.build].kind in Factory.RAILS and player.builder.path.size() > 1:
		for piece in player.builder.path:
			var other: Factory.B = player.w.fac.at(piece[0])
			var no: String = ""
			if not (player.builder.build == "track" and other and other.kind in Factory.RAILS):
				no = player.w.fac.can_place(player.builder.build, piece[0])
			if no != "":
				return no
		return ""
	var first: Factory.B = player.w.fac.at(player.builder.path[0][0])
	var again := first != null and first.kind == "belt" and first.type == player.builder.build
	if (
			start
			and again
			and first.rot != player.builder.path[0][1]
			and player.w.fac.at(player.builder.path[0][0] + Factory.DIRS[first.rot])
	):
		return "Branch off with a parting of waters"
	for i in range(1, player.builder.path.size()):
		var building: Factory.B = player.w.fac.at(player.builder.path[i][0])
		if building == null:
			var no: String = player.w.fac.can_place(player.builder.build, player.builder.path[i][0])
			if no != "":
				return no if no_dive == "" else no_dive
		if building == null:
			continue
		if not Factory.beltlike(building):
			return "Something is in the way" if no_dive == "" else no_dive
		if building.kind == "belt" and building.rot != player.builder.path[i][1]:
			return "Another stream is in the way" if no_dive == "" else no_dive
	return (
			"" if again and (player.builder.path.size() > 1 or first.rot != player.builder.path[0][1])
			else player.w.fac.can_place(player.builder.build, player.builder.path[0][0])
	)


## Why one of these pieces cannot stand. The middle of a roof has nothing to rest on until the pieces before it lie.
func unfit() -> String:
	for i in player.builder.path.size():
		var no: String = (
				player
				.w
				.fac
				.can_place(
						player.builder.build,
						player.builder.path[i][0],
						player.builder.path[i][1]
				)
		)
		if (
				no != ""
				and (
						i == 0
						or Data.BUILDINGS[player.builder.build].layer != 1
						or player.w.fac.piece(player.builder.path[i][0], 0) == null
				)
		):
			return no
	return ""


## Where a drawn stream meets something it goes under it, once burrows are learned.
func dive() -> void:
	if (
			player.builder.path.size() < 2
			or not player.builder.build.begins_with("belt")
			or not player.w.may_build("tunnel")
	):
		return
	var planned := Dive.plan(
			player.w.fac,
			player.builder.build,
			player.builder.path,
			Dive.tier(player.builder.build, player.w.st.techs)
	)
	player.builder.path = planned.path
	player.builder.under = planned.under
	no_dive = planned.why
