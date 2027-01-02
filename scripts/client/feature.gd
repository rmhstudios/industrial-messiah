class_name Feature extends Node3D
## What one feature shows and asks, hung into the client. `World.FEATURES` lists them, docs/architecture/parts.md, "Parts and features",
## says when each of these is called. Its rules are in a Part of the same name. Make nodes in `_ready`: `w` and `id` are there by then,
## the other features may not be.

var w: World
var id := ""

## A server message World itself does not know. True when it was this feature's, then no other is asked.
func on(_m: String, _d: Variant) -> bool: return false
## What its part says in `hello`, once, before the first `state`.
func hello(_d: Dictionary) -> void: pass
## What its part says in `state`, twice a second. {} when it has nothing to say, so that what has ended goes away.
func state(_d: Dictionary) -> void: pass
## What its part packs in `swift`, five times a second, but nothing while there is nothing near. A packet may be lost.
func swift(_b: PackedByteArray) -> void: pass

## What you could use there, on foot: {use, text, ...} or {}. Comes before vehicles and buildings, so be precise about where one has to look.
func aim(_o: Vector3, _dir: Vector3) -> Dictionary: return {}
## The use key on a target of this feature. False: it is handled like any other. True: `released` follows as for `command`.
func use(_target: Dictionary) -> bool: return false
## A key or button of a feature, by its name in `Pad.EXTRA`. Whoever says true hears `released` when it is let go or a window opens.
## Also asked for `jump` while the body is not your own: carried by a friend, or `Player.bound`. That one is not released.
func command(_a: String) -> bool: return false
func released(_a: String) -> void: pass
## The button was taken away: the controller is gone, or the hand went to the mouse. Nobody decided to let go.
func dropped(a: String) -> void: released(a)

## True: the hands belong to this feature. It is asked before sword, tools and building, and what it answers true to is its own.
func busy() -> bool: return false
## A key of this feature that makes sense where you stand, for the end of the usual row. "": none.
func tip() -> String: return ""
func press() -> bool: return false
func release() -> void: pass
## Right mouse or the guard button, down and up again. Up only comes to whoever took down.
func guard(_down: bool) -> bool: return false
## While busy: which row of `Pad.MAP` the controller goes by, "" for the one on foot, and the line at the bottom of the screen, "" for the usual one.
func pad_mode() -> String: return ""
func hint() -> String: return ""
## Asked of the busy one: why what your hands hold cannot go or be done where you aim, for the plate under the crosshair. "": it can.
func refusal() -> String: return ""
## A card of yours beside the crosshair that the plate must not lie on, or null.
func refusal_card() -> Control: return null

## Places to be found from afar, each frame: [where, one or two words, colour].
func marks() -> Array: return []
## Where you have to go right now: [place, a word]. It takes the place of the guide's mark, on the radar and at the edge of the picture as well. []: nowhere.
func goal() -> Array: return []
## What everybody has to know while it lasts, in the line where a raid is announced. "": nothing.
func line() -> String: return ""
## True: this feature has the top middle now, so the manna strip and its band make way.
func crowns() -> bool: return false

## Marks on the radar and on the large map. `at` turns a place of the world into one on `c`, or into INF where it cannot be seen.
func map(_c: Control, _at: Callable) -> void: pass
## A blade, a pick or a jawbone of yours came down there, whether or not it met anybody. `most`: how many things it may clear.
func blow(_at: Vector3, _way: Vector3, _most: int) -> void: pass
## Something for the head of the window of this machine, or null. `word`: the same for one without a window, in words behind its name where you look at it.
func of_machine(_b: Factory.B) -> Control: return null
func word(_b: Factory.B) -> String: return ""
## A word behind the name in the line at the bottom while you place a building of that type, its middle at `at`. "": none.
func ghost_word(_type: String, _at: Vector2) -> String: return ""
## The map is drawn: something under fields and buildings. to_map: from metres to the map, k: how long a metre is there. The map may be turned: draw what lies on the ground between `Chart.ground` and `Chart.done`. `map_side` adds rows under its legend.
func on_map(_m: Control, _to_map: Callable, _k: float) -> void: pass
func map_side(_v: VBoxContainer) -> void: pass
## What can be pressed on the large map: [where, what one reads under the pointer, Callable, and how many pixels beside it if its mark does not lie on the place]. Draw it in `map`. `touched`: the ground was pressed there, where
## nothing of this kind is. The first that answers true keeps it.
func spots() -> Array: return []
func touched(_at: Vector2) -> bool: return false

## Who else bends the grass near c: x, y, z of their feet and metres around them, the nearest first. There is room for twelve altogether, people and vehicles take eight at most.
func treads(_c: Vector3) -> PackedVector4Array: return PackedVector4Array()
## Something of yours stands there: where somebody of radius r ends up who comes to p. Asked after what grows, for everyone who walks here.
func round(p: Vector2, _r: float) -> Vector2: return p
## How many times as fast you run.
func pace() -> float: return 1.0

## A foot of that figure came down there, yours or anybody's, within 70 m of the camera.
func foot(_fig: int, _at: Vector3) -> void: pass
## The window of a station of that type is being built: a card of its own under the usual ones. What changes goes into `HUD.live`.
func bench(_type: String, _v: Control) -> void: pass

## Every frame, after the figures have moved: a head or a hand is where it will be drawn.
func step(_dt: float) -> void: pass
## Behind the loading cover: show what appears during play once. Not without a screen nor for staged pictures, so make nothing here.
func warm(_stand: Node3D) -> void: pass

## Before and after the window is drawn once behind that cover: fill it with something, so that every kind of control is made then.
func rehearse(_on: bool) -> void: pass
## [id, title] puts a button for its window into the journal, [] does not. `hud.open(id)` works either way. A third entry is a Callable: then the button does that instead, and there is no window.
func page() -> Array: return []
## Fills the window, title row included, see `HUD.header`. Also called once while loading, whatever `page` says then.
func draw_page(_c: Control) -> void: pass
func page_size() -> Vector2: return Vector2(1040, 640)
