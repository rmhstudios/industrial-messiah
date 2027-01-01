class_name Keeps extends RefCounted
## The keeps of the captains as maps in letters, one letter for a tile of 2 m. Host and clients read the same one, so what stands there and what is seen
## of it never part. First row in the north (-z), the middle of the map on the rock it stands on, the gate towards the field.
##
## `#` wall, `.` floor under the sky, `,` floor under a roof, `D` a door, `G` the gate, `I` the inner gate, `P` a pillar, `~` slime, `f` a fire,
## `c` a casket, `a` an angel in bonds, behind a door with bars in the hall of a keeper, `1` to `9` where the enemies of that chamber stand, `K` a keeper, `B` the captain, `A` the altar. A blank is outside. Doors, gates,
## the altar and the angel take two letters each. What stands under a letter that is not a floor itself, `roofed` says.
## Only in the hunter's lodge: `=` a ledge, `LEDGE` high, that one walks on, `s` the same with somebody on it who shoots, `/` a stair up to it, two tiles in a row.
## Only in the first forge: `^` a channel of fire one tile wide (a leap goes over it), `+` a grating over it that one walks on and that fire breathes through, `U` a wall that a channel runs under.
## Veils, hammers, shutters, shields on wheels and bellows move, so they are `PROPS`, each known by its place in that list. What those do to people stands in `HAZARD`.

const TILE := 2.0; const N := 36; const LEDGE := 2.4
const HIGH := {og = 6.12, agag = 8.6, nimrod = 6.4, tubal = 7.2}   ## how high the walls are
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
],
## The house of veils, Valley of Dry Bones. Seven narrow chambers round the court, cloth in every doorway and across both long galleries.
agag = [
	"           ###############          ",
	"           #,,,,,,,,,,,,f####       ",
	"           #,,P,,,P,,,P,,D,a#       ",
	"  ######## #,,,K,,,,,,,,,D,a#       ",
	"  #c,,,,f# #,,P,,,P,,,P,,########## ",
	"  #,,,,,,# #f,,,,,,,,,,,f# #,,,,,f# ",
	"  #,,,1,,###########DD######,,,,,,# ",
	"  #,,,,,,D,,,,,,,f,,,,,f,,,#,,,3,,# ",
	"  #,,,,,,D,,,2,,,,2,,,,,2,,D,,,,,,# ",
	"  #,1,,,,#,,f,,,,,,,,,,,,,,D,,,,,,# ",
	"  #,,,,,,###################,,,,,,# ",
	"  #,,,,,,#   #.............#,3,,,,# ",
	"  #f,,,,,#   #.f.........f.#,,,,,,# ",
	"  ###DD#######.............#f,,,,,# ",
	"  #f........f#...P.....P...###DD### ",
	"  #..........#.............#,,,,,f# ",
	"  #..P8...P..#.............#,,,,,,# ",
	"  G..........I......B...A..#,4P,,,# ",
	"  G..........I..........A..#,,,,,,# ",
	"  #..P8...P..#.............#,,P,4,# ",
	"  #..........#.............#,,,,,,# ",
	"  #f........f#...P.....P...#f,,,,,# ",
	"  ###DD#######.............##DD#### ",
	"  #f,,,,,#   #.f.........f.#,,,,,f# ",
	"  #,,,,,,#   #.............#,,,,,,# ",
	"  #,,,,,,###################,,,,,,# ",
	"  #,7,,,,#,f,,,,,,,,,,,,,,,D,,5,,,# ",
	"  #,,,,,,D,,6,,,,,,6,,,,6,,D,,,,,,# ",
	"  #,,,,,,D,,,,,,,f,,,,,,,,f#,,,,,,# ",
	"  #,,,,,,#####DD############,,,,5,# ",
	"  #,,,7,,##,,,,,,,,,,,,f#f,#,,,,,,# ",
	"  #,,,,,f##,,P,,,P,,,P,,D,,#f,,,,c# ",
	"  #########,,,,,,,,,K,,,D,,######## ",
	"          #,,P,,,P,,,P,,#,c#        ",
	"          #f,,,,,,,,,,,,####        ",
	"          ###############           ",
],
## The hunter's lodge, Field of Blood. Two galleries of 44 m north and south, each under ledges, and wide halls at their ends.
nimrod = [
	"    #######              ###########",
	"    #c,,,,#           ####f,,,,,,,f#",
	"    #,,,,,#           #a,D,,,,,,,,,#",
	"    #,,,,f#           #a,D,,P,,,P,,#",
	"  #####DD#################,,,,,,,,,#",
	"  #,,,,,//===s====s====s=#,,,,K,,,,#",
	"  #,,,,,,,,,,,,,,,,,,,,,,#,,,,,,,,,#",
	"  #,,,,,,1,,,,,,,2,,,,2,,D,,P,,,P,,#",
	"  #,,,,,,,,,,1,,,,,,,,,,,D,,,,,,,,,#",
	"  #f,,,,,,,,,,f,,,,,,f,,,#,,,,,,,,f#",
	"  ###DD######################DD#####",
	"    #,,#   #.............#f,,,,,,,c#",
	"  ###DD#####.f.........f.#,,,,,,,,,#",
	"  #f.......#.............#,,,3,,,,,#",
	"  #........#...P.....P...#,,,,,,3,,#",
	"  #........#.............#,,,,,,,,,#",
	"  #....7...#.............#,,,,,,,,f#",
	"  G........I......B...A..#####DD####",
	"  G........I..........A..#.f.......#",
	"  #....7...#.............#.........#",
	"  #........#.............#..4.....=#",
	"  #........#...P.....P...#........s#",
	"  #f.......#.............#.....4..=#",
	"  ###DD#####.f.........f.#......../#",
	"    #,,#   #.............#.f....../#",
	"  ###DD######################DD#####",
	"  #f,,,,,,,,,f,,,,,,f,,,,#,,,,,,,,f#",
	"  #,,,,6,,,,,,,,,5,,,,,,,D,,,,,,,,,#",
	"  #,,,,,,,,6,,,,,,,,,5,,,D,,P,,,P,,#",
	"  #,,,,,,,,,,,,,,,,,,,,,,#,,,,,,,,,#",
	"  #,,,,,//==s==,,,,=s==//#,,,,K,,,,#",
	"  ##############DD########,,,,,,,,,#",
	"             #,,,,,,#    #,,P,,,P,,#",
	"             #,,,,,,#    #,,,,,,,,,#",
	"             #f,,,,c#    #f,,,,,,,f#",
	"             ########    ###########",
],
## The first forge, Land of Nod. Fire runs out of the furnace along both sides of court and yard, and through every hall.
tubal = [
	"                    ############### ",
	"                    #f,#f,,,,,,,,f# ",
	"  #########         #a,D,,,,,,,,,,# ",
	"  #c,,,,,f#         #a,D,,,P,,P,,,# ",
	"  #,,,,,,,##############,,,,,,,,,,# ",
	"  #,,1,,,,#,,,,,,,^,,,f#,,,,K,,,,,# ",
	"  #,,,,,,,D,,,,,,,+,,,,D,,,,,,,,,,# ",
	"  #,,,,,1,D,,2,,,,+,,,,D,,,P,,P,,,# ",
	"  #,,,,,,,#,,,,,2,^,,2,#,,,,,,,,,,# ",
	"  #f,,,,,,#f,,,,,,^,,,,#,,,,,,,,,f# ",
	"  ####DD##########U##########DD#### ",
	"   U^^++^^^^^U^^^^^^^^^^^^^#,,,,,,# ",
	"   #.........#............^#,3,,,,# ",
	"   #f.......f#............^#,,,,,,# ",
	"   #.........#............^U^^++^^U ",
	"   #...7.....#............^#,,,,,,# ",
	"   #.........#.............#f,,,3,# ",
	"   G.........I......B......###DD### ",
	"   G.........I.............#,,,,,f# ",
	"   #.........#.............#,,,,4,# ",
	"   #...7.....#.........A..^#,,,,,,# ",
	"   #.........#.........A..^U^^++^^U ",
	"   #f.......f#............^#,,,,,,# ",
	"   #.........#............^#,4,,,,# ",
	"   U^^++^^^^^U^^^^^^^^^^^^^#,,,,,c# ",
	"  ####DD##########U##########DD#### ",
	"  #f,,,,,,#f,,,,,,^,,,,#f,,,,,,,,,# ",
	"  #,,,,,,,#,,,,,,,^,,5,#,,,,,,,,,,# ",
	"  #,,6,,,,D,,,,,5,+,,,,D,,,P,,P,,,# ",
	"  #,,,,,,,D,5,,,,,+,,,,D,,,,,,,,,,# ",
	"  #,,,,,,,#,,,,,,,^,,,f#,,,,K,,,,,# ",
	"  #,,,,,6,#####DD#######,,,,,,,,,,# ",
	"  #,,,,,,f#  #,,,,,#   #,,,P,,P,,,# ",
	"  #########  #,,,,,#   #,,,,,,,,,,# ",
	"             #f,,,c#   #f,,,,,,,,f# ",
	"             #######   ############ ",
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
],
agag = [
	["agag_veil", 5.5, 13.62, 0], ["agag_veil", 8.38, 7.5, 1], ["agag_veil", 20.5, 6.62, 0], ["agag_veil", 26.38, 8.5, 1], ["agag_veil", 30.5, 13.38, 0], ["agag_veil", 29.5, 21.38, 0], ["agag_veil", 27.62, 26.5, 1], ["agag_veil", 14.5, 28.38, 0], ["agag_veil", 23.38, 31.5, 1], ["agag_veil", 5.5, 21.38, 0], ["agag_veil", 9.62, 27.5, 1],   # in the doorways
	["agag_veil", 11.8, 7.3, 1], ["agag_veil", 14.8, 8.7, 1], ["agag_veil", 17.8, 7.3, 1], ["agag_veil", 23.0, 8.7, 1], ["agag_veil", 12.2, 26.3, 1], ["agag_veil", 17.0, 27.7, 1], ["agag_veil", 20.0, 26.3, 1], ["agag_veil", 23.0, 27.7, 1],   # across the galleries, now on one side and now on the other
	["agag_veil", 16, 2.2, 1], ["agag_veil", 20, 3.8, 1], ["agag_veil", 15, 32.8, 1], ["agag_veil", 19, 31.2, 1], ["agag_veil", 31.3, 17.0, 0], ["agag_veil", 29.0, 25.0, 0], ["agag_veil", 32.0, 27.6, 0], ["agag_veil", 19.0, 15.6, 1], ["agag_veil", 19.0, 19.4, 1],
	["agag_couch", 25.5, 17.5, 1], ["agag_screen", 8, 14.9, 0], ["agag_screen", 8, 20.1, 0], ["agag_screen", 30.5, 9.4, 0], ["agag_screen", 5.6, 26.6, 0], ["agag_screen", 17, 12.6, 0], ["agag_screen", 17, 22.4, 0],
	["agag_heap", 5.0, 8.0, 0, 0.0, 0.9], ["agag_heap", 7.4, 10.6, 1, 0.0, 0.7], ["agag_heap", 11.4, 20.5, 2, 0.0, 0.7], ["agag_heap", 4.0, 29.4, 1], ["agag_heap", 7.2, 24.4, 0, 0.0, 0.65], ["agag_heap", 32.0, 29.6, 3, 0.0, 0.75], ["agag_heap", 0.3, 22.8, 0], ["agag_heap", 0.4, 12.4, 2, 0.0, 0.8],
	["agag_line", 20, 14, 0], ["agag_line", 20, 21, 0], ["agag_line", 7.5, 16, 0, 1.45, 0.833], ["agag_line", 7.5, 19, 2, 1.45, 0.833],
	["agag_drop", 17, 10, 2], ["agag_drop", 23, 10, 2], ["agag_drop", 17, 25, 0], ["agag_drop", 23, 25, 0], ["agag_drop", 27, 15, 1], ["agag_drop", 27, 20, 1], ["agag_drop", 13, 14, 3], ["agag_drop", 13, 21, 3], ["agag_drop", 13, 15, 1], ["agag_drop", 13, 20, 1],
	["agag_drop", 2, 15, 1], ["agag_drop", 2, 20, 1], ["agag_drop", 16, 0, 2], ["agag_drop", 20, 0, 2], ["agag_drop", 15, 35, 0], ["agag_drop", 19, 35, 0],
	["agag_tower", 2, 13, 1], ["agag_tower", 2, 22, 1], ["agag_tower", 13, 10, 0, 0.0, 1.25], ["agag_tower", 27, 10, 1, 0.0, 1.4], ["agag_tower", 13, 25, 2, 0.0, 1.35], ["agag_tower", 27, 25, 3, 0.0, 1.2], ["agag_tower", 2, 3, 3, 0.0, 0.85], ["agag_tower", 2, 32, 1, 0.0, 0.9], ["agag_tower", 34, 4, 2, 0.0, 0.9], ["agag_tower", 34, 32, 0, 0.0, 0.8],   # the crown: veiled heads
	["agag_mast", 0.2, 15.4, 0], ["agag_mast", 0.2, 19.6, 0],
],
nimrod = [
	["nimrod_crown", 0.6, 13.4, 1, 14.0, 0.5], ["nimrod_crown", 0.6, 21.6, 1, 14.0, 0.5], ["nimrod_crown", 5.5, 13.1, 2, 4.9, 0.42], ["nimrod_crown", 5.5, 21.9, 0, 4.9, 0.42], ["nimrod_crown", 12.1, 17.5, 3, 4.9, 0.5], ["nimrod_tower", 0.6, 13.4, 0], ["nimrod_tower", 0.6, 21.6, 1],
	["nimrod_mantlet", 10.5, 8.3, 0], ["nimrod_mantlet", 16.0, 8.4, 0], ["nimrod_mantlet", 20.0, 8.2, 0], ["nimrod_mantlet", 9.3, 26.9, 2], ["nimrod_mantlet", 19.0, 26.8, 2], ["nimrod_mantlet", 31.0, 23.2, 3], ["nimrod_mantlet", 14.0, 15.6, 3], ["nimrod_mantlet", 14.0, 19.4, 3],   # to be pushed
	["nimrod_hatch", 12, 4, 2], ["nimrod_hatch", 15, 4, 2], ["nimrod_hatch", 18, 4, 2], ["nimrod_hatch", 21, 4, 2], ["nimrod_hatch", 11, 31, 0], ["nimrod_hatch", 13, 31, 0], ["nimrod_hatch", 20, 31, 0], ["nimrod_hatch", 22, 31, 0], ["nimrod_hatch", 8, 12, 2], ["nimrod_hatch", 8, 23, 0], ["nimrod_hatch", 15, 10, 2], ["nimrod_hatch", 21, 10, 2], ["nimrod_hatch", 15, 25, 0], ["nimrod_hatch", 21, 25, 0], ["nimrod_hatch", 2, 15, 1], ["nimrod_hatch", 2, 20, 1],
	["nimrod_shutter", 12, 4.5, 2, 4.34], ["nimrod_shutter", 15, 4.5, 2, 4.34], ["nimrod_shutter", 18, 4.5, 2, 4.34], ["nimrod_shutter", 21, 4.5, 2, 4.34], ["nimrod_shutter", 11, 30.5, 0, 4.34], ["nimrod_shutter", 13, 30.5, 0, 4.34], ["nimrod_shutter", 20, 30.5, 0, 4.34], ["nimrod_shutter", 22, 30.5, 0, 4.34], ["nimrod_shutter", 8, 12.5, 2, 4.34], ["nimrod_shutter", 8, 22.5, 0, 4.34], ["nimrod_shutter", 15, 10.5, 2, 4.34], ["nimrod_shutter", 21, 10.5, 2, 4.34], ["nimrod_shutter", 15, 24.5, 0, 4.34], ["nimrod_shutter", 21, 24.5, 0, 4.34], ["nimrod_shutter", 1.5, 15, 1, 4.34], ["nimrod_shutter", 1.5, 20, 1, 4.34],
	["nimrod_hides", 18.0, 13.0, 0], ["nimrod_hides", 18.0, 22.0, 0], ["nimrod_hides", 23.5, 14.2, 1], ["nimrod_hides", 23.5, 20.8, 1], ["nimrod_hides", 8.6, 15.2, 1], ["nimrod_hides", 30.2, 20.6, 1],   # hung up, one behind the other
	["nimrod_cage", 9.7, 13.8, 0], ["nimrod_cage", 9.7, 21.2, 3], ["nimrod_cage", 33.1, 18.9, 1], ["nimrod_cage", 27.0, 15.4, 2], ["nimrod_cage", 33.2, 3.0, 1],
	["nimrod_quarry", 6.0, 8.4, 0], ["nimrod_quarry", 13.0, 8.6, 1], ["nimrod_quarry", 20.0, 6.8, 2], ["nimrod_quarry", 23.4, 6.8, 0], ["nimrod_quarry", 5.0, 28.4, 1], ["nimrod_quarry", 15.4, 28.6, 0], ["nimrod_quarry", 22.0, 26.8, 2], ["nimrod_quarry", 6.0, 2.2, 0], ["nimrod_quarry", 31.6, 13.0, 1], ["nimrod_quarry", 33.2, 6.0, 0], ["nimrod_quarry", 27.0, 30.0, 1], ["nimrod_quarry", 17.6, 33.4, 0],
	["bones", 33.0, 23.6, 0], ["bones", 4.0, 14.2, 1], ["bones", 16.0, 23.4, 2], ["bones", 33.0, 32.6, 3], ["bones", 4.2, 6.6, 0], ["bones", 28.6, 22.6, 2],
],
tubal = [
	["tubal_furnace", 25.55, 17.5, 1], ["tubal_anvil", 22.4, 17.5, 1], ["tubal_trough", 22.6, 14.0, 0], ["tubal_ingots", 15.0, 13.0, 0], ["tubal_ingots", 15.0, 22.4, 1],   # the court
	["tubal_hammerframe", 14.6, 5.75, 1], ["tubal_hammerframe", 14.6, 8.25, 1], ["tubal_hammerframe", 20.4, 5.75, 1], ["tubal_hammerframe", 20.4, 8.25, 1], ["tubal_hammerframe", 13.4, 26.75, 1], ["tubal_hammerframe", 13.4, 29.25, 1], ["tubal_hammerframe", 20.4, 26.75, 1], ["tubal_hammerframe", 20.4, 29.25, 1],
	["tubal_hammer", 14.6, 5.75, 1], ["tubal_hammer", 14.6, 8.25, 1, 3.3], ["tubal_hammer", 20.4, 5.75, 1, 3.3], ["tubal_hammer", 20.4, 8.25, 1], ["tubal_hammer", 13.4, 26.75, 1, 3.3], ["tubal_hammer", 13.4, 29.25, 1], ["tubal_hammer", 20.4, 26.75, 1], ["tubal_hammer", 20.4, 29.25, 1, 3.3],   # up or down here as if it were one moment of their beat
	["tubal_bellows", 32.3, 5.0, 0], ["tubal_bellows", 32.3, 30.0, 0], ["tubal_bellows_skin", 32.3, 5.0, 0, 0.86], ["tubal_bellows_skin", 32.3, 30.0, 0, 0.86],
	["tubal_wheel", 21, 10.675, 2, 3.6], ["tubal_wheel", 21, 24.325, 0, 3.6], ["tubal_wheel", 10, 10.675, 2, 3.6], ["tubal_wheel", 10, 24.325, 0, 3.6], ["tubal_wheel", 28.4, 0.675, 2, 3.6], ["tubal_wheel", 12.32, 15.0, 1, 3.4, 0.55], ["tubal_wheel", 12.32, 20.4, 1, 3.4, 0.55], ["tubal_wheel", 6.0, 2.675, 2, 3.4, 0.6], ["tubal_wheel", 5.4, 32.325, 0, 3.4, 0.6], ["tubal_wheel", 28.4, 34.325, 0, 3.6],
	["tubal_ingots", 4.2, 7.0, 1], ["tubal_ingots", 8.3, 4.2, 0], ["tubal_ingots", 32.4, 23.0, 0], ["tubal_ingots", 28.7, 19.2, 1], ["tubal_ingots", 4.3, 30.6, 1], ["tubal_ingots", 14.8, 33.2, 0], ["tubal_ingots", 5.2, 14.0, 0], ["tubal_trough", 11.0, 20.4, 1], ["tubal_trough", 25.0, 5.0, 1], ["tubal_trough", 25.0, 30.4, 1], ["tubal_trough", 7.6, 27.2, 0],
	["tubal_chimney", 11.2, 2.9, 0], ["tubal_chimney", 18.7, 2.7, 0, 0.0, 1.25], ["tubal_chimney", 11.4, 32.7, 1, 0.0, 1.1], ["tubal_chimney", 21.0, 32.7, 0, 0.0, 0.85], ["tubal_chimney", 35.2, 17.2, 2, 0.0, 1.1],
	
]}
const SIZE := {bed = Vector2(1.95, 2.95), table = Vector2(3.6, 1.6), stool = Vector2(0.75, 0.75), casket = Vector2(0.95, 0.60), altar = Vector2(1.45, 0.75), pillar = Vector2(0.9, 0.9),
	agag_couch = Vector2(2.2, 2.0), agag_screen = Vector2(1.36, 0.24), agag_tower = Vector2(1.0, 1.0),
	nimrod_mantlet = Vector2(1.15, 0.55), nimrod_cage = Vector2(1.2, 1.2), nimrod_hides = Vector2(2.1, 0.3), nimrod_fire = Vector2(0.9, 0.9),
	tubal_anvil = Vector2(1.5, 0.75), tubal_furnace = Vector2(3.6, 1.9), tubal_bellows = Vector2(2.1, 3.9), tubal_trough = Vector2(1.7, 0.75), tubal_ingots = Vector2(1.0, 0.7), tubal_crucible = Vector2(1.1, 1.1)
}   ## half of what each keeps of the floor, before it is turned. One walks through bones and climbs over rubble

## What hurts, before it is turned: half of the ground it covers, measured from the middle of the tile or from the prop, and how high. `lift`: how high a hammer hangs before it falls.
const HAZARD := {tubal_hammer = {half = Vector2(2.25, 0.75), high = 1.6, lift = 3.3}, channel = {half = Vector2(1.0, 0.62), high = 0.6}, grating = {half = Vector2(1.0, 0.62), high = 1.9}, slime = {half = Vector2(1.0, 1.0), high = 0.3}}
## Every prop of one name, by its place in the list: [place, middle in metres, quarter turns, height].
static func things(id: String, n: String) -> Array:
	var o := []
	for i in PROPS[id].size(): var p: Array = PROPS[id][i]; if p[0] == n: o.append([i, spot(p[1], p[2]), p[3], p[4] if p.size() > 4 else 0.0])
	return o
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
static func walked(k: String) -> bool: return not "# PA~U^".contains(k)   ## one may stand there. Slime can be waded through, but nobody would
static func inside(k: String) -> bool: return not "# U".contains(k)
## How high the floor lies there: 0, or on a ledge and on the stair up to it more.
static func height(id: String, p: Vector2) -> float:
	var t := tile(p); var k := at(id, t.x, t.y)
	if k == "=" or k == "s": return LEDGE
	if k != "/": return 0.0
	for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		for n in [1, 2]: if "=s".contains(at(id, t.x + d.x * n, t.y + d.y * n)) and (n == 1 or at(id, t.x + d.x, t.y + d.y) == "/"): return LEDGE * clampf((2.0 - n) * 0.5 + 0.25 + (p - spot(t.x, t.y)).dot(Vector2(d)) / (2.0 * TILE), 0.0, 1.0)
	return 0.0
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
	var step := func(q: Vector2, to: Vector2) -> bool: return height(id, to) - height(id, q) < 0.8   # up a stair, and down from anywhere
	var free := func(q: Vector2) -> bool: var t := tile(q); return walked(at(id, t.x, t.y)) and not held.has(q)
	var flood := func(shut: String) -> Dictionary:
		var seen := {}; var todo: Array[Vector2] = []
		for t in all(id, "G"): todo.append(spot(t.x, t.y) + Vector2.ONE * 0.5)
		while not todo.is_empty():
			var q: Vector2 = todo.pop_back(); if seen.has(q) or not free.call(q): continue
			var t := tile(q); if shut.contains(at(id, t.x, t.y)): continue
			seen[q] = true; for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: if step.call(q, q + d): todo.append(q + d)
		return seen
	var way: Dictionary = flood.call(""); var before: Dictionary = flood.call("I")
	for r in N:
		for c in N:
			var k := at(id, c, r); var m := spot(c, r); var near := false; if " #~U^".contains(k): continue
			for a in range(-2, 2): for b in range(-2, 2): near = near or way.has(m + Vector2(a + 0.5, b + 0.5))
			if not near and not held.has(m + Vector2.ONE * 0.5) and not (k == "f" and at(id, c + 1, r) == " "): o.append("%s at %d, %d cannot be reached" % [k, c, r])
			if "123456789KBcfas".contains(k) and held.has(m + Vector2.ONE * 0.5): o.append("something stands on %s at %d, %d" % [k, c, r])
	for k in "BA": for t in all(id, k): for a in [Vector2(1.5, 0.5), Vector2(-1.5, 0.5)]: if before.has(spot(t.x, t.y) + a): o.append("a way leads round the inner gate")
	for k in "KDca": for t in all(id, k): if not before.has(spot(t.x, t.y) + Vector2.ONE * 0.5): o.append("%s at %d, %d lies behind the inner gate" % [k, t.x, t.y])
	for r in N: for c in N: if walked(at(id, c, r)):
		if not inside(at(id, c - 1, r)) and not inside(at(id, c + 1, r)) or not inside(at(id, c, r - 1)) and not inside(at(id, c, r + 1)): if at(id, c, r) != "f": o.append("narrow at %d, %d" % [c, r])
	return o

# ---------------------------------------------------------------- where it stands in the world
const IDS: Array[String] = ["og", "agag", "nimrod", "tubal"]   ## by house. The keep of house i stands on the rock beside field 4 + i
static func field(id: String) -> int: return IDS.find(id) + 4
static func of_field(f: int) -> String: return IDS[f - 4] if f >= 4 and f < 8 else ""
## The middle, on even metres, so that tiles of a keep lie on tiles of the works.
static func middle(ter: Terrain, id: String) -> Vector2: return ter.outposts[field(id)].snapped(Vector2(2, 2))
## Quarter turns that bring the gate, which looks to -x on the map, to the side of the field.
static func turn(id: String) -> int: return posmod(roundi((Data.erg_center(field(id)).angle() - PI) / (PI * 0.5)), 4)
## From the map to the world and back. The first is for places, `.basis_xform` for directions.
static func frame(ter: Terrain, id: String) -> Transform2D: return Transform2D(turn(id) * PI * 0.5, middle(ter, id))
static func to_map(ter: Terrain, id: String, p: Vector2) -> Vector2: return frame(ter, id).affine_inverse() * p
## How high its floor lies. The rock is all but flat there, and the floor covers what is left.
static func floor_y(ter: Terrain, id: String) -> float: var m := middle(ter, id); return ter.bed_height(m.x, m.y)
## Whose walls are round this place, or nearer than `more` metres to it: "" for nobody's.
static func here(ter: Terrain, p: Vector2, more := 0.0) -> String:
	for id in IDS: var q := (p - middle(ter, id)).abs(); if maxf(q.x, q.y) < N * TILE * 0.5 + more: return id
	return ""
