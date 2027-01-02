class_name PlayerInput
extends RefCounted
## Keys and buttons of the mouse: which deed they are, who holds it down and who hears that it was let go.

var player: Player
var konami := []
## Keys and buttons of the mouse alike, see `Binds`. Two keys can hold one deed: the first to go down begins it, the
## last to come up ends it.
## deed -> the keys that hold it down -> did `Input` know of the press? Tests press without
var held_by := { hit = {}, guard = {} }
## who builds dashes when Ctrl is let go and nothing was pressed with it: Ctrl+Z takes back what was built
var lone := 0

# ---------------------------------------------------------------- what belongs to a feature
## who took a key or a mouse button also hears that it was let go. kept: action -> feature
var kept := {}


func _init(body: Player) -> void:
	player = body


func take_event(event: InputEvent) -> void:
	if not player.control or player.sky.input(event):
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.view.turn_by(event.relative)
	elif player.tools.picking and Favourites.digit(event) >= 0 and Favourites.digit(event) < 6:
		player.w.feature("gestures").take(Favourites.digit(event))
	elif player.builder.build != "" and Favourites.at(Favourites.digit(event)) != "":
		player.w.hud.take(Favourites.at(Favourites.digit(event)))
	elif event is InputEventKey or event is InputEventMouseButton:
		pressed(event)


func pressed(event: InputEvent) -> void:
	var code: int = event.button_index if event is InputEventMouseButton else event.physical_keycode
	if not event.pressed: # by the bare code, whatever else is held by now
		if lone == code:
			lone = 0
			player.deeds.command("roll")
		for held_deed: String in held_by:
			if (held_by[held_deed].erase(code) or code in Binds.codes(held_deed)) and held_by[held_deed].is_empty():
				_hand(held_deed, false)
		return
	if event is InputEventKey:
		if event.echo:
			return
		lone = 0
		secret(code)
	# held, unless the settings say press
	for held_deed in ["run", "kneel"]:
		if code in Binds.codes(held_deed):
			player.deeds.command(held_deed)
	var deed := Binds.action(event)
	match deed:
		"hit", "guard":
			# one that `Input` knows to be up was let go unheard
			var already: bool = held_by[deed].keys().any(
					func(other): return other != code and (not held_by[deed][other] or Binds.pressed(other))
			)
			held_by[deed][code] = Binds.pressed(code)
			if not already:
				_hand(deed, true)
		"closer":
			player.view.zoom(0.9)
		"farther":
			player.view.zoom(1.1)
		"copy":
			player.deeds.command(deed)
		"roll" when (
				code in Binds.PURE
				and (player.builder.build != "" or player.builder.removing or player.w.feature("trowel").out)
		):
			lone = code
		_:
			_deed(deed)


func _hand(deed: String, down: bool) -> void:
	if deed == "guard":
		player.deeds.raise_guard(down)
		if player.rmb and (player.builder.build != "" or player.builder.removing):
			player.builder.set_build("")
	elif down:
		player.deeds.press()
	else:
		player.deeds.release()


func _deed(deed: String) -> void:
	match deed:
		"view":
			player.view.see(not player.view.seeing())
		"sword":
			player.blade.take(1)
		"tool":
			player.blade.take(2)
		"hands":
			player.blade.take(0)
		"turn", "turn_back", "swap", "trowel", "remove", "use", "auto":
			player.deeds.command(deed)
		"shield", "plant", "lifter", "overview", "jump", "roll":
			player.deeds.command(deed)
		_:
			if Pad.EXTRA.has(deed) and not Pad.EXTRA[deed][2]:
				player.deeds.command(deed)


## Letting go is looked up every frame: a window that opens, or another program, swallows the event.
func watch() -> void:
	if not player.control:
		let_go()
	for action in kept.keys():
		if not player.held(action):
			var feature: Feature = kept[action]
			kept.erase(action)
			feature.released(action)


func let_go() -> void:
	for deed: String in held_by:
		held_by[deed].clear()
	var left := player.deeds.lmb_by
	var right := player.deeds.rmb_by
	player.deeds.lmb_by = null
	player.deeds.rmb_by = null
	if left:
		left.release()
	if right:
		right.guard(false)


func secret(code: int) -> void:
	konami.append(code)
	if konami.size() > 10:
		konami.pop_front()
	if konami == [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT, KEY_B, KEY_A]:
		Net.send("egg", ["egg_code"])
		player.w.fx.burst("spice", player.pos)
		for i in 6:
			player.w.fx.burst("blast", player.pos + Vector3.UP * i)
