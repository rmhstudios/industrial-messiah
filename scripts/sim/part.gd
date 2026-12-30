class_name Part extends RefCounted
## One feature's rules, hung into the sim. `Sim.PARTS` lists them, docs/ARCHITECTURE.md, "Parts and features", says when each of
## these is called. Every player a part is given is in `s.players`.

var s: Sim
var id := ""

static func names(l: Array) -> String: return l[0] if l.size() == 1 else ", ".join(l.slice(0, -1)) + " and " + l[-1]

## An action the sim itself does not know. True when it was this part's, then nobody else is asked.
func request(_p: Sim.P, _act: String, _a: Array) -> bool: return false
## 10 times a second, after everything else moved.
func tick(_dt: float) -> void: pass
func second() -> void: pass
func joined(_p: Sim.P) -> void: pass
## Before anything of theirs is given back or let go.
func left(_p: Sim.P) -> void: pass
## Out of everybody's reach: nothing hurts them.
func safe(_p: Sim.P) -> bool: return false
## What serpents hear of it: [place, loudness, id of an entity or 0]. A fourth value makes it a lure, and names the peer who is one. The
## serpents of the works do not hear lures: a part calls its own, with `Sim.spawn_worm(..., home)`, and those hear nothing else.
func noises() -> Array: return []
## How much of a serpent's blow of `n` reaches somebody. All parts are asked in turn, 0 hurts nobody.
func spare(_p: Sim.P, n: float, _e: Sim.Ent) -> float: return n
## What somebody has here that would be gone when another machine takes over, and that goes along with them, see Passing. `unpack` gets it back over there,
## after `joined`. It was written by another machine: believe nothing of it unread.
func luggage(_p: Sim.P) -> Dictionary: return {}
func unpack(_p: Sim.P, _d: Dictionary) -> void: pass
## Something worth telling happened, see `Sim.happen`. For recording and counting. No rule may hang on it, but for the few that docs/ARCHITECTURE.md names.
func heard(_what: String, _who: String, _data: Array) -> void: pass
## For everyone, twice a second, so keep it small. Empty is not sent.
func state() -> Dictionary: return {}
## For this one player, 5 times a second, over a channel that may lose it: what moves and is wrong again at once. At most 1200 bytes. Empty is not sent.
func swift(_p: Sim.P) -> PackedByteArray: return PackedByteArray()
## What somebody who joins must know in full.
func hello(_p: Sim.P) -> Dictionary: return {}
## How many items more somebody can carry, see `Sim.pack_max`.
func pack_room(_p: Sim.P) -> int: return 0
## How much of something there is while this feature has a say in it, see `Data.MODS` and `Sim.mod`. Call `s.mods_changed()` when an answer changes.
func mod(_key: String) -> float: return 1.0
## What is saved, and back. Empty is not saved. `take` bears missing and strange keys: those keep their default.
func keep() -> Dictionary: return {}
func take(_d: Dictionary) -> void: pass
## What could go into another garden with the ark: [{kind, id, name, icon, data}]. `id` tells the rows of this part apart, `data` is all that the
## part of the same name over there needs, and no client hears of it.
func cargo() -> Array: return []
## Such a row, in a new world in which nobody is yet.
func unload(_row: Dictionary) -> void: pass
## What goes over without a place aboard. `old` is the same part in the world they leave.
func follow(_old: Part) -> void: pass
