class_name Warning extends Object
## What the large warnings say. The rules send only which one it is and about whom, see `Sim.warn`, so nothing depends on the words.

const SERPENT := "Get onto rock, or stand still"

## {big, sub, line, kind}. big and sub stand under the lintel for a moment. Without them it is a line at the side, like any other news. line: as it is read again later. {} for one we do not know.
static func of(code: String, a := []) -> Dictionary:
	match code:
		"serpent": return {big = "SERPENT", sub = SERPENT, line = "Serpent", kind = "worm"}
		"serpent_called": return {big = "SERPENT", sub = "The ram's horn called it. Stand well clear", line = "Serpent. The ram's horn called it", kind = "worm"}
		"serpent_rogue": return {line = "Rogue serpent. It comes for the base", kind = "worm"}
		"serpent_old", "serpent_old_you" when a.is_empty(): return {}
		"serpent_old": return {line = "The old serpent comes for the %s" % str(a[0]).replace("_", " "), kind = "worm"}
		"serpent_old_you": return {line = "The old serpent comes for %s" % a[0], kind = "worm"}   # a player, by name
		"raid", "raid_sudden":
			if a.is_empty() or not a[0] is int or a[0] < 0 or a[0] >= Data.HOUSES.size(): return {}
			var d: Dictionary = Data.HOUSES[a[0]]; var t: String = ("%s approaches" if code == "raid" else "%s is upon you") % d.name
			return {big = t, sub = d.motto, line = "%s. \"%s\"" % [t, d.motto], kind = "raid"}
	return {}
