class_name CaptainWay extends RefCounted
## The tricks of one captain, one object for each fight. `Captains` does what all of them have in common: rows, turning, walking, the blows of Data.CAPTAINS, the
## parry, his health. What a captain has beyond that he overrides here, in parts/captains/ID.gd.

## The part holds the fight and the fight holds this. It does not hold them in turn, or a fight and its world would never go out of memory.
var part: Captains:
	get: return _part.get_ref()
var s: Sim:
	get: return _part.get_ref().s
var f: Captains.Fight:
	get: return _f.get_ref()
var _part: WeakRef; var _f: WeakRef

func _init(p: Captains, f_: Captains.Fight) -> void: _part = weakref(p); _f = weakref(f_)
func row(r: Array) -> Array: return r                        ## a row is about to begin: what he does instead
func risen() -> void: pass                                     ## he stands and the fight begins
func begun(_act: String) -> void: pass                         ## an act has just begun and was told
func tick(_folk: Array, _dt: float) -> void: pass              ## while he fights, whatever he does
func choose(_folk: Array, _dt: float) -> bool: return false    ## between rows, true: this has done it, and nothing else is chosen
func after(_folk: Array) -> bool: return false                 ## an act is over, true: this has begun what follows
func hurt(n: float, _peer: int) -> float: return n             ## what a blow of n takes from him
func seen(folk: Array) -> Array: return folk                 ## those of them he sees, and so goes for
func unseen(_folk: Array, _dt: float) -> void: pass            ## between rows, and he sees none of them
func may(_to: Vector2) -> bool: return true                   ## may he step there?
func harm(_p: Sim.P) -> float: return 1.0                      ## how much more the blow of this act does to them, as they stand
func pace() -> float: return 1.0                               ## how fast the time of his act runs
func staggered() -> void: pass                                 ## a parry has reached him
func over() -> void: pass                                      ## he has fallen or sleeps again: clear away what stands about
func state() -> Dictionary: return {}                          ## what who joins must know beyond his act
func request(_p: Sim.P, _a: Array) -> void: pass               ## somebody asks: request("captain", [id, ...]), a is what follows the id. Trust nothing in it
func tell(what: Array, to := 0) -> void: s.emit.call("captain_x", [f.id] + what, to)   ## to the `CaptainShow` of the same name, see `on` there
