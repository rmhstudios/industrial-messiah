class_name Keeps extends RefCounted
## The keeps of the captains as maps in letters, one letter for a tile of 2 m. Host and clients read the same one, so what stands there and what is seen
## of it never part. First row in the north (-z), the middle of the map on the rock it stands on, the gate towards the field.
##
## `#` wall, `.` floor under the sky, `,` floor under a roof, `D` a door, `G` the gate, `I` the inner gate, `P` a pillar, `~` slime, `f` a fire,
## `c` a casket, `a` an angel in bonds, behind a door with bars in the hall of a keeper, `1` to `9` where the enemies of that chamber stand, `K` a keeper, `B` the captain, `A` the altar. A blank is outside. Doors, gates,
## the altar and the angel take two letters each. What stands under a letter that is not a floor itself, `roofed` says.

const TILE := 2.0; const N := 36
const MAPS := {
## The king's bedchamber, Vale of Siddim. Six chambers and two halls round the court: each has two ways, and either way round comes to both keepers.
og = [
	"                                    ",
	"             #########              ",
	"     #########,,,f,,,##             ",
	"    ##,,,,,,#,,,,,,,,,##########    ",
	"   ##,,f2,,f#,,P,,,P,,D,,,,f,,,#    ",
	"   #c,~~~,,,#,,,,K,,,,D,,,,,4,,#    ",
	"   #,,~~~~,,D,,,,,,,,,###DD##,,#    ",
	"   #,,~~~~,,D,3P,,,P,,##,,,##,,#    ",
	"   #,,,~~~,,#,,,,,,,,,##,4,##,f#    ",
	"   #,,,,,,2,##,,,f,,,###,,c##,,#    ",
	"   #,,,,,f,##################,,#    ",
	"   ##DD######.........#######DD###  ",
	"  ##.....###...........##,,f,,,,,## ",
	"  #.......#..f.......f..#,,,,,,,,f# ",
	"f #...P...#...P....P....#,,,,5,,,,# ",
	"  #......f#.............#,,P,,,P,,# ",
	"  #....1..#.............#,,,,,,,,,# ",
	"  G.......I....B...A....#,5,,,,,,,# ",
	"  G.......I........A....#,,,,,,,,,# ",
	"  #...1...#.............#,,,,,,,,,# ",
	"  #......f#.............#,,P,5,P,,# ",
	"f #...P...#...P....P....#,,,,,,,,,# ",
	"  #.......#..f.......f..#,,,,,5,,f# ",
	"  ##.....###...........##,,f,,,,,## ",
	"   ##DD######.........######DD####  ",
	"   #,,,f,##############~~.....f#    ",
	"   #,8,,,#####,,,f,,,##~.....6.#    ",
	"   #,,,8,####,,,,,,,,,#..~~~~..#    ",
	"   #,,,,,,,fD,,P,,,P,,#..~~~~..#    ",
	"   ##f,,,,,,D,,,,K,,7,D..~~~~..#    ",
	"    #####DD##,,,,,,,,,D.6......#    ",
	"       #,,,###,f,,,,f##...f...##    ",
	"       #c,,# ####DD############     ",
	"       #####    #,,#                ",
	"                #aa#                ",
	"                ####                ",
]}
## What stands in it: name, column and row of its middle, quarter turns to the left it faces from north, how high it stands, how large. What hangs on a
## wall, and a `horn`, is given by the tile of that wall and looks away from it.
const PROPS := {og = [
	["bed", 22.35, 17.5, 1], ["table", 29.0, 17.5, 1], ["stool", 30.75, 16.3, 0], ["stool", 30.6, 18.7, 1], ["stool", 27.3, 18.0, 2],
	["horn", 2, 14.2, 1, 0.0, 1.5], ["horn", 2, 20.8, 1, 0.0, 1.5], ["horn", 10, 13.3, 1, 0.0, 1.7], ["horn", 10, 21.7, 1, 0.0, 1.7],   # the crown: it is seen from the field
	["horn", 14.5, 10, 0, 5.6, 1.35], ["horn", 19.5, 10, 0, 5.6, 1.35], ["horn", 14.5, 25, 2, 5.6, 1.35], ["horn", 19.5, 25, 2, 5.6, 1.35], ["horn", 24, 14.0, 3, 5.6, 1.35], ["horn", 24, 21.0, 3, 5.6, 1.35],
	["hearth", 2.8, 12.4, 0, 6.1, 1.5], ["fire", 2.8, 12.4, 0, 9.3, 1.9], ["hearth", 2.8, 22.6, 0, 6.1, 1.5], ["fire", 2.8, 22.6, 0, 9.3, 1.9],
	["hanging", 14, 10, 2], ["hanging", 20, 10, 2], ["hanging", 14, 25, 0], ["hanging", 20, 25, 0], ["hanging", 24, 14, 1], ["hanging", 24, 21, 1], ["horn", 24, 15.6, 1], ["horn", 24, 19.4, 1], ["shield", 24.45, 17.5, 1, -2.6, 2.0],   # over his bed
	["hanging", 10, 15, 1], ["hanging", 10, 20, 1],
	["hanging", 34, 15, 1], ["hanging", 34, 20, 1], ["hanging", 15, 1, 2], ["hanging", 19, 1, 2], ["hanging", 15, 32, 0], ["hanging", 20, 32, 0],
	["shield", 34, 17.5, 1], ["shield", 24, 14, 3], ["shield", 24, 21, 3], ["shield", 12, 4, 3], ["shield", 22, 3, 1], ["shield", 22, 8, 1], ["shield", 12, 31, 3], ["shield", 22, 28, 1],
	["chain", 29.2, 14.2, 0], ["chain", 28.7, 21.3, 1], ["chain", 15.5, 7.4, 0], ["chain", 18.6, 3.2, 1], ["chain", 19.4, 29.7, 0], ["chain", 14.4, 27.3, 1], ["chain", 5.2, 7.2, 0], ["chain", 7.4, 4.1, 1], ["chain", 25.2, 8.2, 0], ["chain", 7.0, 27.0, 1],
	["bones", 32.6, 13.6, 0], ["bones", 26.6, 21.9, 1], ["bones", 13.7, 8.4, 2], ["bones", 9.4, 25.9, 1], ["bones", 10.4, 3.7, 3], ["bones", 22.6, 25.6, 0], ["bones", 28.4, 30.8, 2], ["bones", 12.2, 13.0, 0], ["bones", 20.8, 30.4, 1],
	["rubble", 3.7, 13.3, 0], ["rubble", 21.8, 12.6, 1], ["rubble", 12.3, 22.4, 2], ["rubble", 29.3, 25.3, 0], ["rubble", 30.3, 8.6, 1], ["rubble", 5.1, 26.2, 3], ["rubble", 4.4, 9.4, 1],
]}
const SIZE := {bed = Vector2(1.95, 2.95), table = Vector2(3.6, 1.6), stool = Vector2(0.75, 0.75), casket = Vector2(0.95, 0.60), altar = Vector2(1.45, 0.75), pillar = Vector2(0.9, 0.9)}   ## half of what each keeps of the floor, before it is turned. One walks through bones and climbs over rubble

static func at(id: String, c: int, r: int) -> String:
	return MAPS[id][r][c] if c >= 0 and r >= 0 and c < N and r < N else " "
## The middle of a tile, or of a place between tiles, in metres from the middle of the keep.
static func spot(c: float, r: float) -> Vector2: return Vector2(c - (N - 1) * 0.5, r - (N - 1) * 0.5) * TILE
static func tile(p: Vector2) -> Vector2i: return Vector2i((p / TILE + Vector2.ONE * N * 0.5).floor())
## Every tile with one of these letters, row by row.
static func all(id: String, letters: String) -> Array[Vector2i]:
	var o: Array[Vector2i] = []
	for r in N: for c in N: if letters.contains(at(id, c, r)): o.append(Vector2i(c, r))
	return o
static func walked(k: String) -> bool: return not "# PA~".contains(k)   ## one may stand there. Slime can be waded through, but nobody would
static func inside(k: String) -> bool: return not "# ".contains(k)
## Is there a roof? Of a letter that does not say so itself the nearest floor does.
static func roofed(id: String, c: int, r: int) -> bool:
	for w in 5:
		var n := 0
		for b in range(-w, w + 1): for a in range(-w, w + 1): var k := at(id, c + a, r + b); n += int(k == "," or k == "D" and w == 0) - int(k == "." or w == 0 and "GI".contains(k))
		if n != 0: return n > 0
	return false
## Two letters that stand for one thing: [middle in metres, true if they lie side by side from west to east].
static func pairs(id: String, letter: String) -> Array:
	var o := []
	for t in all(id, letter):
		if at(id, t.x + 1, t.y) == letter: o.append([spot(t.x + 0.5, t.y), true])
		elif at(id, t.x, t.y + 1) == letter: o.append([spot(t.x, t.y + 0.5), false])
	return o
## The middle of the doorway that shuts the angel in. Its bars stand there.
static func cell(id: String) -> Array:
	var a: Array = pairs(id, "a"); var o := []
	for d in pairs(id, "D"): if o.is_empty() or d[0].distance_to(a[0][0]) < o[0].distance_to(a[0][0]): o = d
	return o
## What is wrong with a map: places nobody can walk to from the gate, ways into the court that go round its gate, ways narrower than two tiles. Empty if all is well.
static func flaws(id: String) -> PackedStringArray:
	var o: PackedStringArray = []; var held := {}   # the metres that something stands on
	for p: Array in PROPS[id]:
		if not SIZE.has(p[0]): continue
		var h: Vector2 = SIZE[p[0]]; var m := spot(p[1], p[2]); if p[3] % 2 == 1: h = Vector2(h.y, h.x)
		for a in range(-8, 9): for b in range(-8, 9): var q := Vector2(floorf(m.x) + a + 0.5, floorf(m.y) + b + 0.5); if absf(q.x - m.x) < h.x + 0.3 and absf(q.y - m.y) < h.y + 0.3: held[q] = true
	var free := func(q: Vector2) -> bool: var t := tile(q); return walked(at(id, t.x, t.y)) and not held.has(q)
	var flood := func(shut: String) -> Dictionary:
		var seen := {}; var todo: Array[Vector2] = []
		for t in all(id, "G"): todo.append(spot(t.x, t.y) + Vector2.ONE * 0.5)
		while not todo.is_empty():
			var q: Vector2 = todo.pop_back(); if seen.has(q) or not free.call(q): continue
			var t := tile(q); if shut.contains(at(id, t.x, t.y)): continue
			seen[q] = true; for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: todo.append(q + d)
		return seen
	var way: Dictionary = flood.call(""); var before: Dictionary = flood.call("I")
	for r in N:
		for c in N:
			var k := at(id, c, r); var m := spot(c, r); var near := false; if " #~".contains(k): continue
			for a in range(-2, 2): for b in range(-2, 2): near = near or way.has(m + Vector2(a + 0.5, b + 0.5))
			if not near and not held.has(m + Vector2.ONE * 0.5) and not (k == "f" and at(id, c + 1, r) == " "): o.append("%s at %d, %d cannot be reached" % [k, c, r])
			if "123456789KBcfa".contains(k) and held.has(m + Vector2.ONE * 0.5): o.append("something stands on %s at %d, %d" % [k, c, r])
	for k in "BA": for t in all(id, k): for a in [Vector2(1.5, 0.5), Vector2(-1.5, 0.5)]: if before.has(spot(t.x, t.y) + a): o.append("a way leads round the inner gate")
	for k in "KDca": for t in all(id, k): if not before.has(spot(t.x, t.y) + Vector2.ONE * 0.5): o.append("%s at %d, %d lies behind the inner gate" % [k, t.x, t.y])
	for r in N: for c in N: if walked(at(id, c, r)):
		if not inside(at(id, c - 1, r)) and not inside(at(id, c + 1, r)) or not inside(at(id, c, r - 1)) and not inside(at(id, c, r + 1)): if at(id, c, r) != "f": o.append("narrow at %d, %d" % [c, r])
	return o
