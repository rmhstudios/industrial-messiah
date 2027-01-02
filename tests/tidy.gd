extends RefCounted
## A world and its parts hold each other, so one that a test drops stays in memory: hundreds of them, and the machine kills a test for want of it.
## Every runner of tests calls `start` before the first and `up` after each.
static func start() -> void: Sim.born = []; Sim.strays = []
## Lets go of all worlds made since. One that something else holds as well fails the test: in the game it would stay for good too.
static func up() -> void:
	for w: WeakRef in Sim.born: var s: Sim = w.get_ref(); if s: s.forget()
	var left: int = Sim.born.filter(func(w): return w.get_ref() != null).size(); Sim.born = []
	if left: print("  FAIL %d worlds stay in memory after they were forgotten" % left)
	if Sim.strays: print("  FAIL dropped on opening: %s" % [Sim.strays.slice(0, 5)]); Sim.strays = []   # either a save was not what the game writes, or `SimSaveClean.cleaned` does not know something that is
