class_name PlayerBuilder
extends RefCounted
## The plan in your hand: which building, which way round, where it would stand and why it cannot.

var player: Player
var build := ""
var rot := 0
var removing := false
var drag := Vector2i(9999, 0)
var ghost: Node3D
var over := false
var cursor := Vector3.INF
var why := ""
var path: Array = []
var under: Array = [] ## the tiles that a drawn stream passes below
var line_side := 0


func _init(body: Player) -> void:
	player = body


func set_build(type: String) -> void:
	player.deeds.lay_down()
	if player.decked() and not type in Data.DECK_MAY:
		type = ""
	build = (
			type if (
					player.stands()
					and not player.bound
					and not player.swims
					and not player.clings()
					and not player.idle()
					and not player.w.full()
			)
			else ""
	)
	removing = false
	if build != "":
		player.tools.mime = 0
	drag = Vector2i(9999, 0)
	path = []
	for piece in player.ghosts.pieces:
		piece.queue_free()
	player.ghosts.pieces = []
	player.ghosts.kit_rot = -1
	player.w.hud.on_build(build)


## Walls stand on the edge nearest to where you look. While you draw a line they keep to the side it began with.
func wall_at(point: Vector3) -> Array:
	var tile := Factory.tile(point)
	var share := Vector2(point.x * 0.5 - tile.x, point.z * 0.5 - tile.y)
	var best := []
	var bd := 9.0
	for edge in [
		[tile, 0, share.x],
		[tile + Vector2i(1, 0), 0, 1.0 - share.x],
		[tile, 1, share.y],
		[tile + Vector2i(0, 1), 1, 1.0 - share.y],
	]:
		if edge[2] < bd and (drag.x == 9999 or edge[1] == line_side):
			bd = edge[2]
			best = [edge[0], edge[1]]
	return best


func tile_at(point: Vector3) -> Vector2i:
	if build != "" and Data.BUILDINGS[build].get("layer", 0) == 2:
		return wall_at(point)[0]
	var span: int = Data.BUILDINGS[build].size if build != "" else 1
	return Vector2i(floori((point.x - span + 1.0) / 2.0 + 0.0), floori((point.z - span + 1.0) / 2.0 + 0.0))
