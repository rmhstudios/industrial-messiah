class_name Part extends RefCounted
## One feature's rules, hung into the sim. `Sim.PARTS` lists them, docs/ARCHITECTURE.md, "Parts and features", says when each of
## these is called. Every player a part is given is in `s.players`.

var s: Sim
var id := ""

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
## Something worth telling happened, see `Sim.happen`. For recording and counting, no rule may hang on it.
func heard(_what: String, _who: String, _data: Array) -> void: pass
## For everyone, twice a second, so keep it small. Empty is not sent.
func state() -> Dictionary: return {}
## What somebody who joins must know in full.
func hello(_p: Sim.P) -> Dictionary: return {}
## How much of something there is while this feature has a say in it, see `Data.MODS` and `Sim.mod`. Call `s.mods_changed()` when an answer changes.
func mod(_key: String) -> float: return 1.0
## What is saved, and back. Empty is not saved. `take` bears missing and strange keys: those keep their default.
func keep() -> Dictionary: return {}
func take(_d: Dictionary) -> void: pass
