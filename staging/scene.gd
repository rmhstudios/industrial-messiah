extends Node
## What every file in staging/scenes extends. The director makes one node of the file and hangs it under itself, so the tree and the window are at hand as they are
## for the director. What a picture moves, the camera and the count of time and frames, is the director's: the names here only pass it on.
## A file says in `serves` which picture names are its own, and of each:
##   play     the function that plays the picture from its beginning to its end
##   played   it ends by itself: the director only counts the time. Else it counts frames too and takes the picture after `frames` of them, 26 if not said
##   still    instead of play: the function that poses a picture which the director then takes
##   place    the function that puts the camera, each frame, instead of the director's
##   tick     a function that runs every frame after that
##   waits    only frames are counted, and no time: the picture is taken after so many
##   early, staged, planted, timed, settled
##            static functions `(s: Sim, o: Dictionary)` that build the situation before there is a world, at five places of `Director.prepare`
##   hub      false: staged without the hub
##   clock    the time of day if --clock does not say one
## A name that ends in * stands for all that begin with what is before it.

var director: Director
var w: World:
	get: return director.w
var a: Dictionary:
	get: return director.a
var t: float:
	get: return director.t
var frames: int:
	get: return director.frames
var cam: Camera3D:
	get: return director.cam
	set(v): director.cam = v
var done: bool:
	get: return director.done
	set(v): director.done = v

static func serves() -> Dictionary:
	return {}

static func _flat(s: Sim) -> Vector2:
	return Director._flat(s)

func o_hud() -> bool:
	return director.o_hud()

func place() -> void:
	director.place()

func set_script_done() -> void:
	director.set_script_done()

func _friends(sec: float, seen := false) -> void:
	await director._friends(sec, seen)

func _blind(n: int) -> void:
	await director._blind(n)

func _census() -> void:
	await director._census()

func _go(p: Player, v: float) -> void:
	director._go(p, v)

func _key(k: Key, down: bool) -> void:
	director._key(k, down)

func _point(at: Vector3) -> void:
	director._point(at)
