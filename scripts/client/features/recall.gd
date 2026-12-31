extends Feature
## Sends a flyer home, from its station and from the map. The rules are in scripts/sim/parts/recall.gd.

const WAIT := 2.0                  ## seconds until the host must have sent it off
var _sent := {}                    ## id -> seconds left in which it counts as sent

func step(dt: float) -> void: for k: int in _sent.keys(): _sent[k] -= dt; if _sent[k] <= 0.0: _sent.erase(k)
func can(e: Dictionary) -> bool: return Data.HOMES.has(e.kind) and w.ents.view.has(e.id) and not _sent.has(e.id) and e.driver == 0 and not Recall.gone(e.state) and w.mod("flight") > 0.0 and not Recall.there(w.fac, e.kind, e.pos)
func send(e: Dictionary) -> void: _sent[e.id] = WAIT; Net.send("recall", [e.id])
## For the row of one in the window of its station. null: this one is never sent anywhere.
func button(e: Dictionary) -> Control:
	if not Data.HOMES.has(e.kind): return null
	var b := UI.button("Send home", send.bind(e), false, 13); w.hud.live.append(func(): b.visible = can(e)); w.hud.live.back().call(); return b
func spots() -> Array: return w.ents.view.values().filter(can).map(func(e): return [e.pos, Recall.title(e.kind), _ask.bind(e)])
func _ask(e: Dictionary) -> void:
	var v: VBoxContainer = w.feature("pins").sheet(Recall.title(e.kind), 300.0); var r := UI.h(12); v.add_child(r)
	r.add_child(UI.label("%d m away" % e.pos.distance_to(w.player.p2()), 15, UI.DIM)); r.add_child(UI.gap()); r.add_child(UI.button("Send home", func(): send(e); w.hud.lift(), true))
