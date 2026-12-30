class_name CaptainShow extends Node3D
## What is seen and heard of one captain beyond his body and weapon, one object for each kind, made behind the loading cover. The feature `captains` calls it; `c` is
## its entry of `list`: {id, who, view, act, t, len, hits, at, yaw, ...}. Overridden in client/captains/ID.gd.

var w: World; var f: Feature

func warm(_stand: Node3D) -> void: pass                        ## show everything once, tiny, so that nothing is made during play
func begun(_c: Dictionary, _since: float) -> void: pass        ## an act begins
func step(_c: Dictionary, _t0: float, _dt: float) -> void: pass   ## every frame, t0: his `t` of the frame before
func gone(_c: Dictionary) -> void: pass                        ## he is taken out of the world
func state(_d: Dictionary) -> void: pass                       ## for who joins, see CaptainWay.state
func on(_a: Array) -> void: pass                               ## what CaptainWay.tell said
func aim(_dir: Vector3) -> Dictionary: return {}               ## what you can do at something of his with the use key, as `Feature.aim`
func use(_t: Dictionary) -> void: pass                         ## that key
func blow(_at: Vector3, _way: Vector3) -> void: pass           ## your own blade or tool has swung
func harm(_c: Dictionary) -> float: return 1.0                ## as `CaptainWay.harm`, for your own player
func pace(_c: Dictionary) -> float: return 1.0                 ## as `CaptainWay.pace`
func ask(a: Array) -> void: Net.send("captain", [String(name)] + a)   ## to CaptainWay.request, which wants a String and not the node's StringName
