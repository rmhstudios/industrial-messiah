class_name Trophies extends Part
## What the captains, the crooked serpent and the lost treasury leave for the home, each once. Rows of Data.TROPHIES. Each is a building of its own in Data.BUILDINGS whose
## `writ` is its own name: once won it stands in `Sim.techs`, so it is saved, the host and every client know who may build it, and it is told of only once.

func won(type: String) -> bool: return s.techs.has(type)
func _brought(what: String) -> bool: return s.parts.serpent.tamed if what == "skin" else s.parts.scrolls.open if what == "manna" else s.parts.keep.trophies().has(what)
func second() -> void:
	for type: String in Data.TROPHIES:
		if won(type) or not _brought(Data.TROPHIES[type]): continue
		s.techs[type] = true; s.toast("Won for the home: %s" % Data.BUILDINGS[type].name, "good")
## What was won goes along into the next garden.
func follow(old: Part) -> void: for type: String in Data.TROPHIES: if old.s.techs.has(type): s.techs[type] = true
