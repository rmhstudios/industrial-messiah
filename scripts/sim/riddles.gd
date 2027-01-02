class_name Riddles
## What stands on the scrolls, see the part `scrolls`: a verse for the kind of place, and a line that says which way and how far. What is quoted is King
## James wording letter for letter. Never "improve" it. A riddle is a row of numbers, and host and client make the same words of it.

enum { CLIFF, LAKE, GRASS, KEEP, CAVERN, TREASURY }   ## kinds of place. New ones go to the end: they are saved
## By kind: [verse, where it stands].
const SAID := [
	[["O my dove, that art in the clefts of the rock, in the secret places of the stairs, let me see thy countenance.", "Song of Solomon 2:14"], ["The high hills are a refuge for the wild goats; and the rocks for the conies.", "Psalm 104:18"], ["She dwelleth and abideth on the rock, upon the crag of the rock, and the strong place.", "Job 39:28"]],
	[["The waters compassed me about, even to the soul: the depth closed me round about, the weeds were wrapped about my head.", "Jonah 2:5"], ["Hast thou entered into the springs of the sea? or hast thou walked in the search of the depth?", "Job 38:16"], ["Thy way is in the sea, and thy path in the great waters, and thy footsteps are not known.", "Psalm 77:19"]],
	[["Leviathan the piercing serpent, even leviathan that crooked serpent.", "Isaiah 27:1"], ["All flesh is grass, and all the goodliness thereof is as the flower of the field.", "Isaiah 40:6"], ["Dan shall be a serpent by the way, an adder in the path, that biteth the horse heels.", "Genesis 49:17"]],
	[["When a strong man armed keepeth his palace, his goods are in peace.", "Luke 11:21"], ["Walk about Zion, and go round about her: tell the towers thereof.", "Psalm 48:12"], ["Thou preparest a table before me in the presence of mine enemies.", "Psalm 23:5"]],
	[["There is a path which no fowl knoweth, and which the vulture's eye hath not seen.", "Job 28:7"], ["He discovereth deep things out of darkness, and bringeth out to light the shadow of death.", "Job 12:22"], ["He putteth forth his hand upon the rock; he overturneth the mountains by the roots.", "Job 28:9"]],
	[["And I will give thee the treasures of darkness, and hidden riches of secret places.", "Isaiah 45:3"], ["Enter into the rock, and hide thee in the dust.", "Isaiah 2:10"], ["For where your treasure is, there will your heart be also.", "Matthew 6:21"]]]
const WAYS := ["northward", "northward and toward the sunrising", "toward the sunrising", "southward and toward the sunrising", "southward", "southward and toward the going down of the sun", "toward the going down of the sun", "northward and toward the going down of the sun"]
const NUMBERS := ["", "an", "two", "three", "four", "five", "six", "seven", "eight", "nine"]
const STEP := 50.0   ## metres in a hundred cubits: distances are told in whole hundreds

## Which of the eight ways leads from a to b. North is -z.
static func way(a: Vector2, b: Vector2) -> int: var d := b - a; return posmod(roundi(atan2(d.x, -d.y) / (PI * 0.25)), 8)
## Hundreds of cubits from a to b, never less than one.
static func far(a: Vector2, b: Vector2) -> int: return maxi(1, roundi(a.distance_to(b) / STEP))
static func cubits(hundreds: int) -> String:
	@warning_ignore("integer_division")
	var t := hundreds / 10; var h := hundreds % 10; var l := []
	if t: l.append("%s thousand" % ("a" if t == 1 else NUMBERS[mini(t, 9)]))
	if h: l.append("%s hundred" % NUMBERS[h])
	return " and ".join(l) + " cubits"
static func verse(kind: int, i: int) -> Array: return SAID[kind][i % SAID[kind].size()]
## The line under the verse. `first`: from the landing, else from where the scroll lay.
static func steps(way_: int, hundreds: int, first := false) -> String: return "Turn you %s, and measure from %s %s." % [WAYS[way_], "the place of your landing" if first else "where this scroll lay", cubits(hundreds)]
