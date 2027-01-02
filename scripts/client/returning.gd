class_name Returning
extends Node
## A guest whose line to a host breaks calls again by itself and goes on where they stood. For games without the site: in a world online `Online` sees to it.
## Two cases. The line is silent but not given up yet: then a second one is tried beside it, for often only ours is dead. It is given up: then the last
## picture stays, and we call for TRY. See "Coming back by yourself" in docs/networking/line.md.
const QUIET := 8.0    ## seconds without a word from the host until a second line is tried
const SURE := 1000    ## ms that the old line gets to speak again once the second one stands: a host who only stood still answers on both
const CALL := 5000    ## ms for one call
const PAUSES := [1000, 2000, 3000, 5000]   ## ms between two calls, the last for all further ones
const TRY := 90000    ## ms from the loss of the line until we give up
var main: Node; var on := false   ## on: the last picture lies over all, and there is no way back into the old line
var _line: ENetMultiplayerPeer; var _ends := 0; var _due := 0; var _n := 0; var _t0 := 0; var _here := 0; var _why := ""; var _pane: Control

func _ready() -> void: process_mode = PROCESS_MODE_ALWAYS; Net.returning = self
func _exit_tree() -> void:
	_hang_up(); if Net.returning == self: Net.returning = null
## It is over, says Net. True when we see to that. Nobody comes back to a host who has closed, sent them away or never let them in.
func fell(why: String, dead: bool) -> bool:
	if on and Net.reached == Net.AWAY: return true   # said already. The engine says it once more of a line that we close
	if not dead or why == Net.OVER or not on and (Net.reached != Net.IN or main.world == null): return false
	var p := Net.multiplayer.multiplayer_peer; if p: p.close()
	if main.next: main.next.queue_free(); main.next = null; main.get_viewport().disable_3d = false   # it broke again while the world was made
	Net.reached = Net.AWAY; _begin(why); return true
func _process(_dt: float) -> void:
	var silent: bool = Net.sim == null and Net.keeper == null and Net.reached == Net.IN and Net.quiet > QUIET and main.world != null
	if on and Net.reached != Net.AWAY: return   # a line stands, and the world is on its way
	if not on and not silent: _hang_up(); _n = 0; _due = 0; return
	var now := Net.ms(); if on and now - _t0 > TRY: var why := _why; leave(why); return
	if _line == null:
		if now < _due: return
		_here = 0; _line = Net.call_again(); _ends = now + CALL; if _line == null: _wait(now)
		return
	if _line.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED: _line.poll()
	match _line.get_connection_status():
		MultiplayerPeer.CONNECTION_CONNECTED:
			if _here == 0: _here = now
			if on or now - _here > SURE: _go()
		MultiplayerPeer.CONNECTION_DISCONNECTED: _hang_up(); _wait(now)
		_: if now > _ends: _hang_up(); _wait(now)
func _wait(now: int) -> void: _due = now + PAUSES[mini(_n, PAUSES.size() - 1)]; _n += 1
func _hang_up() -> void: if _line: _line.close(); _line = null
func _go() -> void:
	var p := _line; _line = null; _begin(Net.LOST); var old := Net.multiplayer.multiplayer_peer; if old: old.close()   # without a goodbye that nobody hears
	Net.take(p, Net._joined, "", null)
func _begin(why: String) -> void:
	_why = why; if on: return
	on = true; _t0 = Net.ms(); _n = 0; _due = 0; Online._cover("Reconnecting"); _show()
func _show() -> void:
	_pane = Control.new(); _pane.set_anchors_preset(Control.PRESET_FULL_RECT); _pane.mouse_filter = Control.MOUSE_FILTER_IGNORE; Crossing.now.all.add_child(_pane); var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.anchor_right = 1.0; h.anchor_top = 0.91; h.anchor_bottom = 0.91; _pane.add_child(h)
	h.add_child(UI.button("Leave", func(): leave(""))); Pad.host = self; Pad.mouse(true)
func leave(why: String) -> void: if on: Net.stop(); Net.failed.emit(why)
## The world stands again, or there is none to come back to: main.gd says so.
func done(w: World = null) -> void:
	_hang_up(); if not on: return
	on = false; if w: Online.back(w)
	else: Online._seen = {}
	if is_instance_valid(_pane): _pane.queue_free()
	_pane = null
func _input(e: InputEvent) -> void:
	if on and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE: get_viewport().set_input_as_handled(); leave("")
func pad_root() -> Control: return _pane if is_instance_valid(_pane) else null
func pad_back() -> void: leave("")
