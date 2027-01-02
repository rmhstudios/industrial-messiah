extends RefCounted
## What moves in the world besides people, such as a vehicle, a serpent or a raider: `Sim.Ent`.

var id := 0
var kind := ""
var sub := ""
var pos := Vector2.ZERO
var y := 0.0
var yaw := 0.0
var hp := 1.0
var maxhp := 1.0
var state := ""
var t := 0.0
var cd := 0.0
var driver := 0
var auto := false
var hopper := 0.0
var dig := false
var target := Vector2.ZERO
var tid := 0
var lift := 0.0
var pad := 0
var house := -1
var home := 0
var rogue := false
var kills := 0
var hit := false
var dist := 0.0
## By: name of the last player who struck a worm. Giants: seconds until the airlifter is here, its flight, seconds of
## digging until an old worm hears it. Raiders: band: which they came with, see Wrath, pay: what one is worth of the
## usual, way: how they fight, one of Raids.WAYS, heart: 0 once their leader has fallen, then they guard no more,
## firm: until when no blow staggers them, row, row_t: quick blows since they last guarded, and when the last was,
## auto: would step aside from a slow blow now, the rest as in a row of native/src/foes.rs. Harvesters: the band whose
## chains hold it, whether a house has seen this load, where it dug last
@warning_ignore("shadowed_variable_base_class") var call := 0.0
var span := 1.0
var veer := 0.0
var from := Vector2.ZERO
var to := Vector2.ZERO
var quiet := 0.0
var said := 0.0
var queue := 0.0
var bulk := 0.0
var by := ""
var band := 0
var pay := 1.0
var post := Vector2.ZERO
var leash := 0.0
var goal := Vector2.ZERO
var reach := 0.0
var shorn := -1e9
var chain := 0
var wroth := false
var way := 0
var heart := 1.0
var again := 0.0
var owes := false
var turn := 0.0
var firm := -1e9
var row := 0
var row_t := -1e9
var dug := Vector2.INF
var trip: Tracks.Trip
