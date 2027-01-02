extends Node3D
## The captains and the angels in bonds, outside any fight: tools/captain.sh OUT_PREFIX [shot ...]
## `og_acts` is one sheet of the movements a fight gives Og, as the game draws them (scripts/client/captain_view.gd): SIZE=1920x1080 tools/captain.sh OUT/ og_acts
## A pose is either what figures.rs makes of an action ("act:heavy:0.3"), carried over to the joints of a giant by `built`, or a row of POSES: where the hips, the
## feet and the weapon are, and the limbs are solved to reach them. `built` is the few lines that figures.rs still needs.

const PARENT := [0, 0, 1, 1, 1, 4, 0, 6, 1, 8, 0, 10, 9, 9, 7, 11]; const NAMES := ["body", "torso", "head", "cape", "armL", "foreL", "legL", "shinL", "armR", "foreR", "legR", "shinR", "w1", "w2", "footL", "footR"]
enum { BODY, TORSO, HEAD, CAPE, ARML, FOREL, LEGL, SHINL, ARMR, FORER, LEGR, SHINR, W1, W2, FOOTL, FOOTR }
const PIVOT: Array[Vector3] = [Vector3(0, 0.95, 0), Vector3(0, 1.05, 0), Vector3(0, 1.58, 0), Vector3(0, 1.5, 0.02), Vector3(-0.208, 1.44, 0), Vector3(-0.238, 1.16, 0), Vector3(-0.095, 0.95, 0), Vector3(-0.10, 0.52, -0.01), Vector3(0.208, 1.44, 0), Vector3(0.238, 1.16, 0), Vector3(0.095, 0.95, 0), Vector3(0.10, 0.52, -0.01), Vector3(0.24, 0.815, -0.045), Vector3(0.24, 0.815, -0.045), Vector3(-0.10, 0.10, 0.01), Vector3(0.10, 0.10, 0.01)]
const PALM := Vector3(-0.042, -0.012, 0.0); const TURN := Basis(Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1))   ## how a weapon lies in the fist: a quarter turn, edge down
const ACTS := {idle = 0, walk = 1, run = 2, sneak = 3, light = 4, heavy = 5, block = 6, stagger = 9, wind = 10, dead = 11, kneel = 15, aim = 16, sit = 14}
## who: [house 1 to 4, right hand, left hand]
const WHO := {og = [1, "og_post", ""], agag = [2, "agag_blade", "agag_blade"], agag_shade = [2, "agag_blade", "agag_blade"], nimrod = [3, "", "nimrod_bow"], tubal = [4, "tubal_hammer", ""], angel_mill = [1, "", ""], angel_sword = [2, "", ""], angel_camp = [3, "", ""], angel_altar = [4, "", ""]}
## off: how the hips move. feet: [across, ahead, turned, on the toes, lifted], left and right. hilt, point: where the right hand is and which way the blade goes. grab: metres from there
## to the left hand on the same shaft. Lengths in a man's measure, x right, y up, -z ahead.
const POSES := {
	rest = {feet = [[-0.13, 0.05, 0.25, 0, 0], [0.13, -0.03, -0.25, 0, 0]], hilt = Vector3(0.44, 0.80, -0.02), point = Vector3(0.25, -0.62, -0.75)},
	og_stand = {torso = [-0.16, 0.05, 0.02], head = [0.10, -0.1, 0], cape = [0.12, 0, 0], feet = [[-0.19, 0.10, 0.35, 0, 0], [0.17, -0.08, -0.35, 0, 0]], off = Vector3(0.02, -0.035, 0.02), hilt = Vector3(0.44, 0.80, -0.16), point = Vector3(0.05, 0.86, 0.50), hilt2 = Vector3(-0.42, 0.80, -0.10), point2 = Vector3(0, 0, -1)},
	agag_stand = {torso = [0.05, 0.12, 0.03], head = [-0.04, -0.22, -0.06], feet = [[-0.045, 0.10, 0.06, 0, 0], [0.05, -0.08, -0.2, 0, 0]], hilt = Vector3(0.34, 0.98, -0.18), point = Vector3(0.35, -0.75, -0.45), hilt2 = Vector3(-0.40, 1.15, -0.22), point2 = Vector3(-0.25, 0.90, -0.30)},
	nimrod_stand = {torso = [-0.03, 0.22, 0], head = [0.02, -0.24, 0], feet = [[-0.17, 0.10, 0.30, 0, 0], [0.16, -0.10, -0.45, 0, 0]], hilt2 = Vector3(-0.44, 1.12, -0.24), point2 = Vector3(0.06, 1.0, -0.06), hilt = Vector3(0.32, 0.92, -0.18), point = Vector3(0, 0, -1), held = ""},
	nimrod_aim = {own = false, body = [0, -1.15, 0], torso = [-0.06, -0.20, 0.05], head = [0.04, 1.25, 0], feet = [[-0.10, 0.34, 0.10, 0, 0], [0.12, -0.30, -1.30, 0, 0]], off = Vector3(0, -0.07, 0), hilt2 = Vector3(-0.05, 1.50, -0.62), point2 = Vector3(0.10, 1, 0), hilt = Vector3(0.10, 1.52, 0.10), point = Vector3(0, 0.2, -1), poleR = Vector3(0.9, 0.1, 0.4), held = "", drawn = true},
	tubal_lean = {torso = [-0.20, 0.05, 0], head = [0.14, -0.05, 0], cape = [0.1, 0, 0], off = Vector3(0, -0.05, 0.03), feet = [[-0.21, 0.08, 0.35, 0, 0], [0.20, -0.06, -0.35, 0, 0]], own = false, hilt = Vector3(0.08, 1.08, -0.42), point = Vector3(0.0, -1.0, -0.10), hilt2 = Vector3(0.05, 1.20, -0.40), point2 = Vector3(0, 0, -1), hot = 0.0},
	tubal_stand = {torso = [-0.16, 0.10, 0], head = [0.10, -0.10, 0], off = Vector3(0, -0.04, 0.03), feet = [[-0.21, 0.10, 0.35, 0, 0], [0.20, -0.08, -0.35, 0, 0]], hilt = Vector3(0.46, 1.06, -0.30), point = Vector3(0.10, 0.92, 0.42), hilt2 = Vector3(-0.44, 0.84, -0.14), point2 = Vector3(0.1, 0, -1)},
	tubal_blow = {torso = [0.22, 0.45, 0], head = [-0.16, -0.40, 0], off = Vector3(0, -0.06, 0.02), feet = [[-0.22, 0.22, 0.25, 0, 0], [0.22, -0.20, -0.5, 0, 0]], hilt = Vector3(0.38, 1.50, 0.0), point = Vector3(0.40, 0.80, 0.45), grab = -0.45, hot = 1.0},
	og_blow = {torso = [0.30, 0.10, 0], head = [-0.22, -0.05, 0], cape = [0.25, 0, 0], off = Vector3(0, -0.03, 0.02), feet = [[-0.20, 0.20, 0.3, 0, 0], [0.19, -0.18, -0.4, 0, 0]], hilt = Vector3(0.40, 1.60, -0.02), point = Vector3(0.42, 0.85, 0.30), grab = -0.75},
	og_sit = {torso = [-0.30, 0, 0], head = [0.06, 0, 0], off = Vector3(0, -0.40, 0.12), feet = [[-0.24, 0.34, 0.25, 0, 0], [0.22, 0.28, -0.3, 0, 0]], own = false, hilt = Vector3(0.44, 0.98, -0.50), point = Vector3(0.10, 0.95, -0.12), hilt2 = Vector3(-0.30, 0.70, -0.42), point2 = Vector3(0.3, 0, -1)},
	og_low = {torso = [-0.62, 0.05, 0], head = [0.30, -0.05, 0], cape = [0.3, 0, 0], off = Vector3(0, -0.16, 0.10), feet = [[-0.22, 0.34, 0.25, 0, 0], [0.20, -0.22, -0.4, 0, 0]], own = false, hilt = Vector3(0.08, 0.86, -0.62), point = Vector3(-0.02, -0.38, -1.0), grab = -0.6},
	agag_dance = {body = [0, 0.5, 0], torso = [0.10, 0.35, 0.18], head = [0, -0.70, -0.15], off = Vector3(0, 0.02, 0), feet = [[0.02, 0.26, 0.6, 0, 0.0], [0.05, -0.34, 0.2, 0, 0.30]], hilt = Vector3(0.52, 1.62, -0.20), point = Vector3(0.45, 0.80, 0.35), hilt2 = Vector3(-0.56, 1.22, -0.22), point2 = Vector3(-0.80, 0.25, -0.55)},
	mill_bound = {torso = [-0.22, 0, 0], head = [-0.10, 0, 0], own = false, hilt = Vector3(0.55, 1.22, -0.22), point = Vector3(0, 0, -1), hilt2 = Vector3(-0.55, 1.22, -0.22), point2 = Vector3(0, 0, -1), worn = [["angel_mill_shut", [0, 1.36, 0.10], [0, 0, 0]], ["angel_stone", [0, 1.40, 0.22], [0.10, 0, 0]]], things = [["keeps/bonds", [0, -0.10, 0], [0, 0, 0]]]},
	mill_free = {torso = [0.10, 0, 0], head = [0.10, 0, 0], own = false, hilt = Vector3(0.36, 1.98, 0.0), point = Vector3(0, 0, -1), hilt2 = Vector3(-0.36, 1.98, 0.0), point2 = Vector3(0, 0, -1), poleL = Vector3(-1, 0, -0.1), poleR = Vector3(1, 0, -0.1), worn = [["angel_mill_wings", [0, 1.36, 0.10], [0, 0, 0]]], things = [["angel_stone", [0, 3.32, 0.0], [0.25, 0, 0]]]},
	sword_bound = {torso = [-0.10, 0, 0], head = [-0.06, 0, 0], own = false, hilt = Vector3(0.55, 1.22, -0.22), point = Vector3(0, 0, -1), hilt2 = Vector3(-0.55, 1.22, -0.22), point2 = Vector3(0, 0, -1), worn = [["angel_sword_shut", [0, 1.36, 0.10], [0, 0, 0]]], things = [["keeps/bonds", [0, -0.10, 0], [0, 0, 0]], ["angel_blade", [0, 1.96, -0.95], [-1.45, 0, 0]]]},
	sword_free = {torso = [0.03, 0, 0], own = false, hilt = Vector3(0.05, 1.20, -0.30), point = Vector3(0, 1, -0.06), hilt2 = Vector3(-0.05, 1.10, -0.28), point2 = Vector3(0, 0, -1), held = "angel_blade", worn = [["angel_sword_wings", [0, 1.36, 0.10], [0, 0, 0]], ["angel_rays", [0, 1.62, 0.10], [0, 0, 0], 1.0, "head"]]},
	camp_bound = {torso = [-0.18, 0, 0], head = [-0.12, 0, 0], own = false, hilt = Vector3(0.55, 1.22, -0.22), point = Vector3(0, 0, -1), hilt2 = Vector3(-0.55, 1.22, -0.22), point2 = Vector3(0, 0, -1), worn = [["angel_camp_shut", [0, 1.36, 0.10], [0, 0, 0]]], things = [["keeps/bonds", [0, -0.10, 0], [0, 0, 0]], ["angel_pillar", [0, 0, 0], [0, 0, 0], [0.8, 0.62, 0.8]]]},
	camp_free = {torso = [-0.10, 0.10, 0], head = [0.08, -0.05, 0], off = Vector3(0, 0.10, 0), own = false, hilt = Vector3(0.66, 1.62, -0.24), point = Vector3(0.1, 0.9, -0.2), hilt2 = Vector3(-0.42, 1.10, -0.10), point2 = Vector3(0, 0, -1), worn = [["angel_camp_wings", [0, 1.36, 0.10], [0, 0, 0]]], things = [["angel_pillar", [0, 0, 0], [0, 0, 0], 1.0]]},
	altar_bound = {torso = [-0.26, 0, 0], head = [-0.20, 0, 0], own = false, hilt = Vector3(0.55, 1.22, -0.22), point = Vector3(0, 0, -1), hilt2 = Vector3(-0.55, 1.22, -0.22), point2 = Vector3(0, 0, -1), worn = [["angel_altar_shut", [0, 1.36, 0.10], [0, 0, 0]]], things = [["keeps/bonds", [0, -0.10, 0], [0, 0, 0]], ["angel_flame", [0, 0, 0], [0, 0, 0], [0.75, 0.30, 0.75]]]},
	altar_free = {torso = [0.14, 0, 0], head = [0.22, 0, 0], off = Vector3(0, 0.30, 0), own = false, hilt = Vector3(0.34, 2.20, -0.10), point = Vector3(0, 0, -1), hilt2 = Vector3(-0.34, 2.20, -0.10), point2 = Vector3(0, 0, -1), poleL = Vector3(-1, 0, 0), poleR = Vector3(1, 0, 0), worn = [["angel_altar_wings", [0, 1.36, 0.10], [0, 0, 0]]], things = [["angel_flame", [0, 0, 0], [0, 0, 0], 1.0]]},
}
var SHOTS := {
	og_a = {"who": [["og", "og_blow", -0.45, -0.79, -50, 0], ["man", "block", -0.48, -3.66, 75, 0]], "cam": [60, 5, 13, 2.75, 32, -0.6, -1.05], "bg": "court", "clock": 0.95},
	agag_a = {"who": [["agag", "agag_dance", -0.6, -1.05, -60, 0], ["agag_shade", "agag_stand", -0.84, 1.75, -75, 0], ["agag_shade", "agag_dance", -3.47, -2.41, -45, 0], ["man", "block", -0.38, -3.49, 80, 0]], "cam": [60, 5, 10.5, 1.6, 32, -0.6, -1.05], "bg": "court", "clock": 0.95},
	nimrod_a = {"who": [["nimrod", "nimrod_aim", -0.25, -0.44, 30, 0], ["man", "block", -2.3, -3.2, -150, 0]], "cam": [60, 5, 10, 1.8, 32, -0.6, -1.05], "bg": "court", "clock": 0.95},
	tubal_a = {"who": [["tubal", "tubal_blow", -0.5, -0.88, -50, 0], ["man", "block", -0.68, -3.2, 75, 0]], "cam": [60, 5, 10, 2.0, 32, -0.6, -1.05], "bg": "court", "clock": 0.95, "lights": [[-0.8, 3.6, -0.15000000000000002, "ff8a3a", 2.4, 7]]},
	og_b = {"who": [["og", "og_low", -0.15, -0.27, -125, 0], ["man", "block", -1.33, -3.52, 60, 0]], "cam": [60, 5, 12, 1.9, 32, -0.6, -1.05], "bg": "court", "clock": 0.4},
	agag_b = {"who": [["agag", "agag_stand", -1.2, -2.1, -60, 0]], "cam": [60, 5, 8, 1.6, 32, -1.2, -2.1], "bg": "court", "clock": 0.4},
	nimrod_b = {"who": [["nimrod", "nimrod_stand", -0.6, -1.05, -60, 0]], "cam": [60, 5, 8, 1.75, 32, -0.6, -1.05], "bg": "court", "clock": 0.4},
	tubal_b = {"who": [["tubal", "tubal_lean", -0.6, -1.05, -60, 0]], "cam": [60, 5, 8.5, 1.6, 32, -0.6, -1.05], "bg": "court", "clock": 0.95},
	og_c = {"who": [["og", "og_sit", -0.6, -1.05, -60, 0], ["man", "idle", -1.27, -3.21, 60, 0]], "cam": [60, 5, 12, 2.0, 32, -0.6, -1.05], "bg": "court", "clock": 0.4},
	tubal_c = {"who": [["tubal", "act:walk:0.4", -1.2, -2.1, -60, 0]], "cam": [60, 5, 8.5, 1.6, 32, -1.2, -2.1], "bg": "court", "clock": 0.4},
	four = {"who": [["og", "og_stand", 5.0, 0, 0], ["man", "idle", 2.6, -0.3, 0], ["agag", "agag_stand", 0.9, 0, 0], ["nimrod", "nimrod_stand", -2.0, 0, 0], ["tubal", "tubal_stand", -5.2, 0, 0]], "cam": [0, 4, 21, 2.1, 30], "bg": "field"},
	og_acts = {"who": [], "cam": [0, 0, 80, 1.9, 20], "bg": "paper", "raw": true, "sheet": "og"},
	agag_acts = {"who": [], "cam": [0, 0, 80, 1.9, 20], "bg": "paper", "raw": true, "sheet": "agag"},
	nimrod_acts = {"who": [], "cam": [0, 0, 80, 1.9, 20], "bg": "paper", "raw": true, "sheet": "nimrod"},
	tubal_acts = {"who": [], "cam": [0, 0, 80, 1.9, 20], "bg": "paper", "raw": true, "sheet": "tubal"},
	og_turn = {"who": [["og", "og_stand", -4.6, 0, 0], ["og", "og_stand", 0, 0, 90], ["og", "og_stand", 4.6, 0, 180], ["man", "idle", 7.452, 0, 0]], "cam": [0, 4, 22.54, 2.2, 30, 1.38, 0], "bg": "field"},
	og_mask = {"who": [["og", "og_stand", -4.6, 0, 0], ["og", "og_stand", 0, 0, 90], ["og", "og_stand", 4.6, 0, 180], ["man", "idle", 7.452, 0, 0]], "cam": [0, 4, 22.54, 2.2, 30, 1.38, 0], "bg": "mask"},
	og_face = {"who": [["og", "og_stand", 0, 0, 0]], "cam": [20, 0, 6, 3.75, 26], "bg": "field"},
	agag_turn = {"who": [["agag", "agag_stand", -2.9, 0, 0], ["agag", "agag_stand", 0, 0, 90], ["agag", "agag_stand", 2.9, 0, 180], ["man", "idle", 4.698, 0, 0]], "cam": [0, 4, 14.21, 1.75, 30, 0.87, 0], "bg": "field"},
	agag_mask = {"who": [["agag", "agag_stand", -2.9, 0, 0], ["agag", "agag_stand", 0, 0, 90], ["agag", "agag_stand", 2.9, 0, 180], ["man", "idle", 4.698, 0, 0]], "cam": [0, 4, 14.21, 1.75, 30, 0.87, 0], "bg": "mask"},
	agag_face = {"who": [["agag", "agag_stand", 0, 0, 0]], "cam": [20, 0, 4.4, 2.55, 26], "bg": "field"},
	nimrod_turn = {"who": [["nimrod", "nimrod_stand", -3.4, 0, 0], ["nimrod", "nimrod_stand", 0, 0, 90], ["nimrod", "nimrod_stand", 3.4, 0, 180], ["man", "idle", 5.508, 0, 0]], "cam": [0, 4, 16.66, 1.8, 30, 1.02, 0], "bg": "field"},
	nimrod_mask = {"who": [["nimrod", "nimrod_stand", -3.4, 0, 0], ["nimrod", "nimrod_stand", 0, 0, 90], ["nimrod", "nimrod_stand", 3.4, 0, 180], ["man", "idle", 5.508, 0, 0]], "cam": [0, 4, 16.66, 1.8, 30, 1.02, 0], "bg": "mask"},
	nimrod_face = {"who": [["nimrod", "nimrod_stand", 0, 0, 0]], "cam": [20, 0, 4.4, 2.45, 26], "bg": "field"},
	tubal_turn = {"who": [["tubal", "tubal_stand", -3.4, 0, 0], ["tubal", "tubal_stand", 0, 0, 90], ["tubal", "tubal_stand", 3.4, 0, 180], ["man", "idle", 5.508, 0, 0]], "cam": [0, 4, 16.66, 1.6, 30, 1.02, 0], "bg": "field"},
	tubal_mask = {"who": [["tubal", "tubal_stand", -3.4, 0, 0], ["tubal", "tubal_stand", 0, 0, 90], ["tubal", "tubal_stand", 3.4, 0, 180], ["man", "idle", 5.508, 0, 0]], "cam": [0, 4, 16.66, 1.6, 30, 1.02, 0], "bg": "mask"},
	tubal_face = {"who": [["tubal", "tubal_stand", 0, 0, 0]], "cam": [-20, 0, 4.4, 2.35, 26], "bg": "field"},
	angel_mill_bound = {"who": [["angel_mill", "mill_bound", -0.6, -1.05, -60, 0.1], ["man", "idle", -1.0, -3.36, -60, 0]], "cam": [60, 5, 12, 2.35, 32, -0.6, -1.05], "bg": "court", "clock": 0.95, "lights": [[0.68, 2.4, -2.25, "fff0d0", 0.5, 6]]},
	angel_mill_free = {"who": [["angel_mill", "mill_free", -0.6, -1.05, -60, 0.1]], "cam": [60, 5, 12, 2.35, 32, -0.6, -1.05], "bg": "court", "clock": 0.95, "lights": [[0.68, 2.4, -2.25, "fff0d0", 2.2, 6]]},
	angel_sword_bound = {"who": [["angel_sword", "sword_bound", -0.6, -1.05, -60, 0.1], ["man", "idle", -1.0, -3.36, -60, 0]], "cam": [60, 5, 12, 2.35, 32, -0.6, -1.05], "bg": "court", "clock": 0.95, "lights": [[0.68, 2.4, -2.25, "cfd8ff", 0.5, 6]]},
	angel_sword_free = {"who": [["angel_sword", "sword_free", -0.6, -1.05, -60, 0.1]], "cam": [60, 5, 12, 2.35, 32, -0.6, -1.05], "bg": "court", "clock": 0.95, "lights": [[0.68, 2.4, -2.25, "cfd8ff", 2.2, 6]]},
	angel_camp_bound = {"who": [["angel_camp", "camp_bound", -0.6, -1.05, -60, 0.1], ["man", "idle", -1.0, -3.36, -60, 0]], "cam": [60, 5, 12, 2.35, 32, -0.6, -1.05], "bg": "court", "clock": 0.95, "lights": [[0.68, 2.4, -2.25, "ffd0a0", 0.5, 6]]},
	angel_camp_free = {"who": [["angel_camp", "camp_free", -0.6, -1.05, -60, 0.1]], "cam": [60, 5, 12, 2.35, 32, -0.6, -1.05], "bg": "court", "clock": 0.95, "lights": [[0.68, 2.4, -2.25, "ffd0a0", 2.2, 6]]},
	angel_altar_bound = {"who": [["angel_altar", "altar_bound", -0.6, -1.05, -60, 0.1], ["man", "idle", -1.0, -3.36, -60, 0]], "cam": [60, 5, 12, 2.35, 32, -0.6, -1.05], "bg": "court", "clock": 0.95, "lights": [[0.68, 2.4, -2.25, "ffb060", 0.5, 6]]},
	angel_altar_free = {"who": [["angel_altar", "altar_free", -0.6, -1.05, -60, 0.1]], "cam": [60, 5, 12, 2.35, 32, -0.6, -1.05], "bg": "court", "clock": 0.95, "lights": [[0.68, 2.4, -2.25, "ffb060", 2.2, 6]]},
	angel_face = {"who": [["angel_mill", "mill_free", 0, 0, 180]], "cam": [165, 0, 3.0, 2.2, 24], "bg": "field"},
	far40 = {"who": [["og", "og_stand", 8, 0, 0, 0, true], ["agag", "agag_stand", 3.4, 0, 0, 0, true], ["nimrod", "nimrod_stand", -1.6, 0, 0, 0, true], ["tubal", "tubal_stand", -6.4, 0, 0, 0, true], ["man", "idle", -9, 0, 0]], "cam": [0, 3, 40, 2, 28], "bg": "field"},
	agag_c = {"who": [["agag", "agag_dance", -0.6, -1.05, 95]], "cam": [60, 6, 6.5, 1.9, 32, -0.6, -1.05], "bg": "court", "clock": 0.4},
	nimrod_c = {"who": [["nimrod", "nimrod_aim", -0.6, -1.05, 150]], "cam": [60, 6, 6.5, 2.0, 32, -0.6, -1.05], "bg": "court", "clock": 0.4},
	four_mask = {"who": [["og", "og_stand", 5.0, 0, 0], ["man", "idle", 2.6, -0.3, 0], ["agag", "agag_stand", 0.9, 0, 0], ["nimrod", "nimrod_stand", -2.0, 0, 0], ["tubal", "tubal_stand", -5.2, 0, 0]], "cam": [0, 4, 21, 2.1, 30], "bg": "mask"},
}

const SEEN := [["sit", 0.0], ["rise", 1.2], ["walk", 0.2], ["walk", 0.7], ["sweep1", 0.7], ["sweep1", 1.1],
	["sweep2", 0.65], ["sweep2", 0.9], ["great", 0.7], ["great", 1.15], ["great", 1.4], ["stuck", 1.0],
	["free", 0.9], ["free", 1.45], ["great3", 2.45], ["stamp", 0.85], ["stamp", 1.0], ["hand", 0.9],
	["hand", 1.2], ["rage", 1.0], ["stagger", 0.8], ["fall", 1.25], ["fall", 3.0], ["sweep1", 1.3]]
const SEEN_TUBAL := [["sit", 0.5], ["rise", 2.4], ["rise", 5.0 * 0.36], ["walk", 0.2], ["walk", 0.7], ["beat1", 0.45],
	["beat1", 0.7], ["beat2", 0.45], ["beat2", 0.7], ["beat3", 0.45], ["beat3", 0.7], ["beat4", 0.8],
	["beat4", 1.0], ["tongs", 0.8], ["tongs", 1.1], ["charge", 0.7], ["charge", 1.0], ["heat", 1.5],
	["rung", 0.25], ["rage", 1.0], ["rage", 1.7], ["stagger", 0.8], ["fall", 1.25], ["fall", 3.0]]
## Every moment of SEEN in a grid, each run from its act's beginning. The times of the blows are those of the test's stand-in while Data has none.
func sheet(cam: Camera3D, who: String) -> void:
	var view: Script = load("res://scripts/client/captain_view.gd"); var rows: Dictionary = (load("res://scripts/data.gd") as Script).get_script_constant_map().get("CAPTAINS", {})
	var acts: Dictionary = rows[who].acts; var seen: Array = SEEN; var fit: float = 1.0 if who == "og" else view.build(who).scale / 2.3 * 1.25
	if who == "tubal": seen = SEEN_TUBAL
	elif who != "og":   # anybody else: each blow as it is wound up and as it lands, everything else half way through
		seen = []
		for n: String in acts:
			var a: Dictionary = acts[n]; if n == "shade": continue
			if a.has("hit"): seen.append([n, a.hit[0] - 0.25]); seen.append([n, a.hit[0]])
			else: seen.append([n, maxf(a.len, 0.8) * 0.5])
	for i in seen.size():
		@warning_ignore("integer_division")
		var q: Array = seen[i]; var a: Dictionary = acts[q[0]]; var v: Node3D = view.new(who); add_child(v); nodes.append(v); var at := Vector3((2.5 - i % 6) * 8.6, (1.5 - i / 6) * 7.0, 0) * fit
		var far: float = q[1] if q[0] == "walk" else 0.0; var t: float = q[1]
		for k in int(t * 30.0) + 1: v.put(at, deg_to_rad(-55.0), q[0], minf(k / 30.0, t), a.len, PackedFloat32Array(a.get("hit", [])), far * 2.3, 1.0 if q[0] == "walk" else 0.0, 1.0 / 30.0, k == 0)
		var l := Label3D.new(); l.text = "%s %.2f" % [q[0], t]; l.font_size = 72; l.pixel_size = 0.011; l.modulate = Color("3a2349"); l.outline_size = 0; l.position = at + Vector3(0, -0.75, -2.0) * fit; l.scale = Vector3.ONE * fit; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; add_child(l); nodes.append(l)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 29.0 * fit; cam.position = Vector3(0, 1.9, -80); cam.look_at(Vector3(0, 1.9, 0))

var tex: ImageTexture; var img: Image; var stuff := {}; var build: Dictionary
## Joints of a common body -> those of another build: the same turns, each about where the joint of this one is.
static func built(m: Array, at: Array[Vector3]) -> Array:
	var o := m.duplicate()
	for j in range(1, 16): var b: Basis = m[j].basis; o[j] = Transform3D(b, o[PARENT[j]] * at[j] - b * at[j])
	return o
static func size(a: Variant) -> Vector3: return Vector3(a[0], a[1], a[2]) if a is Array else Vector3.ONE * a
static func turn(a: Variant) -> Basis: return Basis.from_euler(Vector3(a[0], a[1], a[2]), EULER_ORDER_YXZ)
func of(who: String) -> Dictionary: return build.get(who, build.get(who.get_slice("_", 0), {}))   ## the build of one of them
func pivots(who: String) -> Array[Vector3]:
	var p := PIVOT.duplicate(); var b: Dictionary = of(who); var g := func(a: Array, s: float) -> Vector3: return Vector3(a[0] * s, a[2], -a[1])
	if b.has("head"): p[HEAD] = g.call(b.head, 1.0)
	for q in [["arm", ARML, ARMR], ["fore", FOREL, FORER]]: if b.has(q[0]): p[q[1]] = g.call(b[q[0]], -1.0); p[q[2]] = g.call(b[q[0]], 1.0)
	if b.has("hand"): p[W1] = g.call(b.hand, 1.0); p[W2] = p[W1]
	return p
## Two bones from a to c, bent towards `pole` -> where the knee is.
static func knee(a: Vector3, c: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var v := c - a; var d := clampf(v.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002); var x := v.normalized(); var y := (pole - x * pole.dot(x)).normalized(); var k := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0); return a + (x * k + y * sqrt(1.0 - k * k)) * l1
static func swing(b: Basis, from: Vector3, to: Vector3) -> Basis: return Basis(Quaternion((b * from).normalized(), to.normalized())) * b
static func pin(b: Basis, p: Vector3, to: Vector3) -> Transform3D: return Transform3D(b, to - b * p)
## The arm reaches for a place with the hand turned as `hand`. s: 0 left, 1 right.
static func arm(m: Array, p: Array, s: int, to: Vector3, hand: Basis, pole: Vector3) -> Transform3D:
	var a := ARMR if s else ARML; var f := FORER if s else FOREL; var h: Vector3 = p[W1] * Vector3(1 if s else -1, 1, 1); var sh: Vector3 = m[TORSO] * p[a]; var l1: float = (p[f] - p[a]).length(); var l2: float = (h - p[f]).length()
	var e := knee(sh, to, l1, l2, m[TORSO].basis * pole); var ub := swing(m[TORSO].basis, p[f] - p[a], e - sh); m[a] = pin(ub, p[a], sh); var dir := (to - e).normalized(); var fb := swing(ub, h - p[f], dir)
	var x := hand.x - dir * hand.x.dot(dir); var y := fb.x - dir * fb.x.dot(dir)
	if x.length() > 0.2 and y.length() > 0.2: fb = Basis(dir, clampf(y.signed_angle_to(x, dir), -1.6, 1.6) * 0.7) * fb   # the forearm turns with the wrist
	m[f] = pin(fb, p[f], e); return pin(hand, h, e + dir * l2)
static func edge(hand: Vector3, elbow: Vector3, point: Vector3) -> Basis:   ## a hand that holds a shaft pointing there: its back stays in line with the arm
	var z := -point.normalized(); var y := elbow - hand; y = (y - z * y.dot(z)).normalized(); return Basis(y.cross(z), y, z)
## -> [joints, right fist, left fist, right weapon, left weapon], in a man's measure
func solve(q: Dictionary, p: Array[Vector3], c: float) -> Array:
	var m := []; m.resize(16); var hips := PIVOT[BODY] + (q.get("off", Vector3.ZERO) as Vector3); var z := [0, 0, 0]
	for j in 16: var b := turn(q.get(NAMES[j], z)); m[j] = pin(b, p[BODY], hips) if j == 0 else m[PARENT[j]] * pin(b, p[j], p[j])
	if q.has("feet"):
		for s in 2:
			var f: Array = q.feet[s]; var t: float = f[3]; var yaw := Basis(Vector3.UP, f[2]); var foot := yaw * Basis(Vector3.RIGHT, -t); var ank := Vector3(f[0], 0.10 * cos(t) + 0.13 * maxf(sin(t), 0.0) + f[4], -f[1]) + yaw * Vector3(0, 0, -(0.13 - 0.13 * cos(t) + 0.10 * sin(t)) if t > 0.0 else 0.0); var a: int = [LEGL, LEGR][s]; var k: int = [SHINL, SHINR][s]; var e: int = [FOOTL, FOOTR][s]
			var h: Vector3 = m[BODY] * p[a]; var kn := knee(h, ank, (p[k] - p[a]).length(), (p[e] - p[k]).length(), yaw * Vector3(signf(p[a].x) * 0.12, 0, -1)); var tb := swing(m[BODY].basis, p[k] - p[a], kn - h); m[a] = pin(tb, p[a], h); var sb := swing(tb, p[e] - p[k], ank - kn); m[k] = pin(sb, p[k], kn); m[e] = pin(foot, p[e], ank)
	if q.has("cape"): m[CAPE] = m[TORSO] * pin(turn(q.cape), p[CAPE], p[CAPE])
	return hands(m, q, p, c)
func hands(m: Array, q: Dictionary, p: Array[Vector3], c: float) -> Array:
	var o := [m, m[FORER], m[FOREL], null, null]; var pole := [q.get("poleL", Vector3(-0.60, -0.75, 0.35)), q.get("poleR", Vector3(0.60, -0.75, 0.35))]
	for s in [1, 0]:
		var k: String = ["2", ""][s]
		if not q.has("hilt" + k): continue
		var at: Vector3 = q["hilt" + k]; var to: Vector3 = q["point" + k].normalized(); var palm := PALM * Vector3(1 if s else -1, 1, 1); if q.get("own", true): at = m[TORSO] * p[TORSO] + m[TORSO].basis * (at - p[TORSO])
		if q.get("own", true): to = m[TORSO].basis * to
		var a: int = [ARML, ARMR][s]; var f: int = [FOREL, FORER][s]; var b := Basis.IDENTITY; var hand := at
		for i in 4: var sh: Vector3 = m[TORSO] * p[a]; var e := knee(sh, hand, (p[f] - p[a]).length(), (p[W1] - p[FORER]).length(), m[TORSO].basis * pole[s]); b = edge(hand, e, to); hand = at - b * palm
		var g := arm(m, p, s, hand, b, pole[s]); o[2 - s] = g; o[4 - s] = Transform3D(b * TURN, g * ((p[W1] + PALM) * Vector3(1 if s else -1, 1, 1)))
	if q.has("grab") and o[3]:
		var w: Transform3D = o[3]; var at: Vector3 = w * Vector3(0, 0, -q.grab / c); var b: Basis = w.basis * TURN.inverse(); var palm := PALM * Vector3(-1, 1, 1); var e := knee(m[TORSO] * p[ARML], at, 0.3, 0.3, m[TORSO].basis * pole[0]); b = edge(at, e, -w.basis.z); o[2] = arm(m, p, 0, at - b * palm, b, pole[0])
	return o
## What figures.rs does, on this body.
func acted(figs: Figures, act: String, t: float, q: Dictionary, p: Array[Vector3], c: float) -> Array:
	var id: int = figs.nat.spawn(1, 1.0); var a: int = ACTS[act]; var sp: float = {walk = 1.3, run = 4.0, sneak = 1.2}.get(act, 0.0); var at := Vector3(0, -500, 0); var n := int((1.0 + t) * 60.0)
	for i in n: at.z -= sp / 60.0; figs.nat.put(id, at, 0, 0, a if a < 4 or i >= 60 else 0, sp, 0.0, 1, 1.0, 0.0); figs.nat.draw(1.0, 0.0); figs.nat.update(1.0 / 60.0, at, 100.0, [], 128)
	var m := []; for j in 16: var x: Transform3D = figs.nat.joint(id, j); m.append(Transform3D(x.basis, x.origin - at - x.basis * PIVOT[j]))
	figs.nat.release(id); m = built(m, p); var w: Basis = m[W1].basis; var h: Vector3 = m[FORER] * p[W1]; var o := [m, pin(w, p[W1], h), m[FOREL], Transform3D(w * TURN, h + w * PALM), null]
	if q.has("grab"): var e := {grab = q.grab, own = false}; var r := hands(m, e, p, c); r[1] = o[1]; r[3] = o[3]; o = r; var wx: Transform3D = o[3]; var at2 := wx * Vector3(0, 0, -q.grab / c); var kn := knee(m[TORSO] * p[ARML], at2, 0.3, 0.3, m[TORSO].basis * Vector3(-0.6, -0.75, 0.35)); var b := edge(at2, kn, -wx.basis.z); o[2] = arm(m, p, 0, at2 - b * (PALM * Vector3(-1, 1, 1)), b, Vector3(-0.6, -0.75, 0.35))
	return o

var row := 0; var nodes: Array[Node] = []
func texels(o: Array) -> void:
	var w := func(at: int, x: Transform3D) -> void: for a in 3: img.set_pixel(at + a, row, Color(x.basis.x[a], x.basis.y[a], x.basis.z[a], x.origin[a]))
	for j in 16: w.call(j * 3, o[0][j])
	w.call(49, o[1]); w.call(52, o[2])
func mesh_of(n: String) -> Mesh:
	if stuff.has(n): return stuff[n]
	var me: Mesh = Mats.model("captains/" + n, true)[0].mesh.duplicate()
	for i in me.get_surface_count(): var s: ShaderMaterial = me.surface_get_material(i).duplicate(); s.set_shader_parameter("joints", tex); me.surface_set_material(i, s)
	stuff[n] = me; return me
## Puts one of them there. how: a row of POSES or act:NAME:SECONDS. far: as it is drawn in the distance.
func stand(figs: Figures, who: String, how: Variant, at: Vector3, yaw: float, far := false) -> void:
	var b: Dictionary = of(who); var c: float = b.scale; var p := pivots(who); var kit: Array = WHO[who]; var q: Dictionary = how if how is Dictionary else {}; var o: Array
	if how is String and how.begins_with("act:"): var a: PackedStringArray = how.split(":"); q = {grab = a[3].to_float()} if a.size() > 3 else {}; o = acted(figs, a[1], a[2].to_float(), q, p, c)
	else: q = q if how is Dictionary else POSES[how]; o = solve(q, p, c)
	texels(o); var root := Transform3D(Basis(Vector3.UP, yaw), at); var big := root * Transform3D(Basis.from_scale(Vector3.ONE * c), Vector3.ZERO); var tail := "_far" if far else ""
	var mm := Mats.multi(mesh_of(who + tail), 1); mm.multimesh.set_instance_transform(0, big); mm.multimesh.set_instance_custom_data(0, Color(row, kit[0], 0, 0)); mm.multimesh.visible_instance_count = 1; mm.custom_aabb = AABB(Vector3(-60, -10, -60), Vector3(120, 40, 120)); add_child(mm); nodes.append(mm); row += 1
	for s in 2:
		var w: String = q.get("held" if s == 0 else "held2", kit[1 + s]); if w == "" or o[3 + s] == null: continue
		var n := thing(w + tail, kit[0]); var x: Transform3D = o[3 + s]; n.transform = root * Transform3D(x.basis.orthonormalized(), x.origin * c); var hot: float = q.get("hot", 0.0)
		for k in n.find_children("*", "Node3D", true, false): if k.name.begins_with("hot") or k.name.begins_with("cold"): k.visible = k.name.begins_with("hot") == (hot > 0.0)
		if w == "nimrod_bow": string(n, n.transform.affine_inverse() * (root * ((o[3] as Transform3D).origin * c)) if q.get("drawn", false) and o[3] else Vector3(0.26, 0, 0), kit[0], tail)
	for w: Array in q.get("worn", []): var tb: Transform3D = o[0][NAMES.find(w[4] if w.size() > 4 else "torso")]; var hang := Vector3(w[1][0], w[1][1], w[1][2]); thing(w[0] + tail, kit[0]).transform = root * Transform3D(tb.basis * turn(w[2]) * Basis.from_scale(size(w[3]) if w.size() > 3 else Vector3.ONE), tb * hang * c)
	for w: Array in q.get("things", []): thing(w[0], kit[0]).transform = root * Transform3D(turn(w[2]) * Basis.from_scale(size(w[3]) if w.size() > 3 else Vector3.ONE), w[1] if w[1] is Vector3 else Vector3(w[1][0], w[1][1], w[1][2]))
## Bends the bow so that its string passes through `nock`, and lays the arrow on it.
func string(n: Node3D, nock: Vector3, house: int, tail: String) -> void:
	var pull := maxf(nock.x - 0.26, 0.0); var a := pull * 0.24; var cord: Node3D
	for k in n.find_children("*", "Node3D", true, false):
		if k.name.begins_with("cord"): cord = k
		if k.name.begins_with("up"): k.rotation.y = -a
		if k.name.begins_with("down"): k.rotation.y = a
	if cord == null: return
	for e: float in [-1.0, 1.0]:
		var c: Node3D = cord if e < 0 else cord.duplicate(); if e > 0: cord.get_parent().add_child(c)
		var tip := Vector3(0, 0, 0.20 * e) + Basis(Vector3.UP, a * e) * Vector3(0.29, 0, 1.40 * e); var d := tip - nock; c.transform = Transform3D(Basis(Quaternion(Vector3.FORWARD, d.normalized())) * Basis.from_scale(Vector3(1, 1, d.length())), nock)
	if pull > 0.0: thing("nimrod_arrow" + tail, house).transform = n.transform * Transform3D(Basis(Quaternion(Vector3.FORWARD, (Vector3(-0.03, 0, 0) - nock).normalized())), nock)
func thing(n: String, house: int) -> Node3D:
	var r := Mats.node("captains/" + n if ResourceLoader.exists("res://assets/models/captains/%s.glb" % n) else n)
	for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count(): if Mats.kind(mi.mesh.surface_get_material(i)) == "house": var h: ShaderMaterial = mi.mesh.surface_get_material(i).duplicate(); h.set_shader_parameter("tint", Data.HOUSES[house - 1].color); mi.set_surface_override_material(i, h)
	add_child(r); nodes.append(r); return r

func keep(id: String) -> Array:
	var L: Dictionary = load("res://tools/keep.gd").lay(id); var lamps := []; var all := []
	for n: String in L:
		for q: Dictionary in Mats.model(n):
			var mesh: Mesh = q.mesh; for i in mesh.get_surface_count(): if Mats.kind(mesh.surface_get_material(i)) == "house": var h: ShaderMaterial = mesh.surface_get_material(i).duplicate(); h.set_shader_parameter("tint", Data.HOUSES[0].color); mesh.surface_set_material(i, h)
			var mm := Mats.multi(mesh, L[n].size()); add_child(mm); all.append(mm)
			for i in L[n].size(): mm.multimesh.set_instance_transform(i, L[n][i] * q.xf); mm.multimesh.set_instance_custom_data(i, Color(0, 1, fmod(i * 0.618, 1.0), 0))
			mm.multimesh.visible_instance_count = L[n].size()
	for t: Transform3D in L["keeps/fire"]: var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.62, 0.32); l.omni_range = 15.0; l.omni_attenuation = 1.1; l.light_energy = 5.0; l.light_specular = 0.4; l.position = t.origin + Vector3.UP * (1.6 if t.basis.y.length() > 1.0 else 0.7); add_child(l); all.append(l); lamps.append(l)
	return [all, lamps]

func _ready() -> void:
	build = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/captains/build.json")); var a := OS.get_cmdline_user_args(); var out: String = a[0]; var want := a.slice(1)
	for f: String in want: if f.ends_with(".json"): SHOTS = JSON.parse_string(FileAccess.get_file_as_string(f)); want.remove_at(want.find(f)); break
	if want.is_empty(): want = PackedStringArray(SHOTS.keys())
	img = Image.create_empty(55, 32, false, Image.FORMAT_RGBAF); tex = ImageTexture.create_from_image(img); var figs := Figures.new(); add_child(figs)
	var sky := SkyView.new(); add_child(sky); sky.sun.shadow_enabled = true; sky.sun.directional_shadow_max_distance = 90.0; var cam := Camera3D.new(); add_child(cam); cam.current = true; cam.far = 3000.0
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); g.mesh = pm; var gm: ShaderMaterial = Mats.slot("stem").duplicate(); for k in ["tint", "tint2", "through"]: gm.set_shader_parameter(k, Color("4aa866"))
	gm.set_shader_parameter("rough", 1.0); g.material_override = gm; add_child(g)
	var ly := CanvasLayer.new(); ly.layer = 0; add_child(ly); var post := ColorRect.new(); var ps := ShaderMaterial.new(); ps.shader = load("res://shaders/post.gdshader"); ps.set_shader_parameter("noise_t", Mats.tex("noise")); post.material = ps; post.set_anchors_preset(Control.PRESET_FULL_RECT); ly.add_child(post)
	var qm := QuadMesh.new(); var im := ShaderMaterial.new(); im.shader = load("res://shaders/ink.gdshader"); im.set_shader_parameter("noise_t", Mats.tex("noise")); im.render_priority = -128; qm.material = im; var ink := MeshInstance3D.new(); ink.mesh = qm; ink.extra_cull_margin = 16384.0; ink.position.z = -1.0; cam.add_child(ink)
	var last := -1.0; var lamps := []; var court := []; var black := StandardMaterial3D.new(); black.albedo_color = Color("3a2349"); black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for v: String in want:
		var s: Dictionary = SHOTS[v] if SHOTS.has(v) else SHOTS.og_acts; for n in nodes: n.free()   # ID_acts of any captain
		nodes.clear(); row = 0; var men := []; var bg: String = s.get("bg", "field")
		if bg == "court" and court.is_empty(): var k := keep(s.get("keep", "og")); court = k[0]; lamps = k[1]
		for n in court: n.visible = bg == "court"
		g.visible = bg != "mask" and bg != "paper"; sky.visible = g.visible; post.visible = bg != "mask" and not s.has("raw"); ink.visible = post.visible
		for w: Array in s.who:
			var at := Vector3(w[2], w[5] if w.size() > 5 else 0.0, w[3]); var yaw := deg_to_rad(w[4])
			if w[0] == "man": men.append([figs.nat.spawn(0, 1.0), at, yaw, ACTS.get(w[1], 0)])
			else:
				var how: Variant = w[1]; if how is String and s.get("poses", {}).has(how): how = clean(s.poses[how])
				stand(figs, w[0], how, at, yaw, w.size() > 6 and w[6])
		tex.update(img); var c: Array = s.cam; cam.fov = c[4] if c.size() > 4 else 30.0; var t := Vector3(c[5], c[3], c[6]) if c.size() > 6 else Vector3(0, c[3], 0); var y := deg_to_rad(c[0]); var pi_ := deg_to_rad(c[1]); cam.position = t + Vector3(sin(y) * cos(pi_), sin(pi_), -cos(y) * cos(pi_)) * c[2]; cam.look_at(t); sky.clock = s.get("clock", 0.40)
		lamps.sort_custom(func(x, z): return x.position.distance_to(t) < z.position.distance_to(t)); for i in lamps.size(): lamps[i].visible = bg == "court" and i < 12; lamps[i].shadow_enabled = i < 4
		for q: Array in s.get("lights", []): var l := OmniLight3D.new(); l.position = Vector3(q[0], q[1], q[2]); l.light_color = Color(q[3]); l.light_energy = q[4]; l.omni_range = q[5]; l.shadow_enabled = true; add_child(l); nodes.append(l)
		if bg == "mask" or bg == "paper":
			var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color("f4ecdf"); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("d8d2ff"); e.ambient_light_energy = 0.75; cam.environment = e
			for n in nodes: for mi in ([n] if n is GeometryInstance3D else n.find_children("*", "GeometryInstance3D", true, false)): if bg == "mask": blacken(mi)
			for b in figs.get_children(): if bg == "mask" and b is GeometryInstance3D: b.visible = true
		else: cam.environment = null
		@warning_ignore("standalone_ternary")
		RenderingServer.global_shader_parameter_set("dark", 0.0) if bg in ["mask", "paper"] else null
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		if s.has("sheet"): sheet(cam, s.sheet)
		var still := absf(sky.clock - last) < 0.01; last = sky.clock
		for k in s.get("frames", 7 if still else 18):   # the light and the eye need a while after a change of the hour
			for f in men: figs.nat.put(f[0], f[1], f[2], f[2], f[3], 0.0, 0.0, 1, 0.0, 0.0)
			figs.update(0.05, cam.position); sky.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; sky.env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; sky._last = -1.0; sky.update(); await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_window().get_texture().get_image().save_png("%s%s.png" % [out, v]); print("LOOK ", v); for f in men: figs.nat.release(f[0])
	get_tree().quit()
## The outline alone: every surface the same plum, moved by the same joints.
func blacken(mi: GeometryInstance3D) -> void:
	var me: Mesh = (mi as MultiMeshInstance3D).multimesh.mesh if mi is MultiMeshInstance3D else (mi as MeshInstance3D).mesh; var n := me.duplicate() as Mesh
	for i in n.get_surface_count():
		var o: ShaderMaterial = (mi.get_surface_override_material(i) if mi is MeshInstance3D and mi.get_surface_override_material(i) else me.surface_get_material(i)); if o == null: continue
		if o.shader.resource_path.contains("gleam"): o = o.duplicate(); o.shader = null; n.surface_set_material(i, o); continue
		var s := o.duplicate() as ShaderMaterial; for k in ["tint", "tint2"]: s.set_shader_parameter(k, Color.BLACK)
		for k in ["glow_power", "detail", "bump", "wear", "dust", "metallic", "through"]: s.set_shader_parameter(k, 0.0)
		s.set_shader_parameter("rough", 1.0); s.set_shader_parameter("house_slot", false); n.surface_set_material(i, s)
	if mi is MultiMeshInstance3D: mi.multimesh.mesh = n
	else: (mi as MeshInstance3D).mesh = n; for i in n.get_surface_count(): mi.set_surface_override_material(i, n.surface_get_material(i))
static func clean(q: Dictionary) -> Dictionary:   ## a pose out of a file: rows of three are places
	var o := {}
	for k in q: o[k] = Vector3(q[k][0], q[k][1], q[k][2]) if k in ["off", "hilt", "point", "hilt2", "point2", "poleL", "poleR"] else q[k]
	if q.has("things"): var l := []; for w: Array in q.things: l.append([w[0], Vector3(w[1][0], w[1][1], w[1][2])] + w.slice(2)); o.things = l
	return o
