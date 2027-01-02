class_name SimSaveCheck
extends RefCounted
## Whether a save can be opened at all, asked before anything is built from it.

const KINDS := {
	seed = TYPE_INT,
	crew = TYPE_INT,
	planet = TYPE_INT,
	buildings = TYPE_ARRAY,
	harvesters = TYPE_ARRAY,
	storage = TYPE_DICTIONARY,
	techs = TYPE_DICTIONARY,
	claims = TYPE_ARRAY,
	stats = TYPE_DICTIONARY,
	level = TYPE_INT,
}
## What else a save may say, and of what kind. A world that goes from hand to hand was written by somebody else's
## machine.
const SHAPES := {
	psalms = TYPE_DICTIONARY,
	glut = TYPE_DICTIONARY,
	days = TYPE_INT,
	storming = TYPE_BOOL,
	great = TYPE_BOOL,
	raids_won = TYPE_INT,
	contracts = TYPE_ARRAY,
	rep = TYPE_ARRAY,
	finished = TYPE_BOOL,
	next_ent = TYPE_INT,
	ruins = TYPE_ARRAY,
	beds = TYPE_DICTIONARY,
	wrecks = TYPE_DICTIONARY,
	gifts = TYPE_DICTIONARY,
	gear = TYPE_DICTIONARY,
	pin = TYPE_ARRAY,
	goals = TYPE_ARRAY,
	hoard = TYPE_DICTIONARY,
	made = TYPE_DICTIONARY,
	parts = TYPE_DICTIONARY,
}
const NUMBERS := ["credits", "extracted", "time"]
const MAYBE := ["clock", "storm", "storm_t", "threat", "worm_cd", "rogue_t", "raid_t", "contract_t", "obj_n"]


static func number(x: Variant) -> bool:
	return (x is float or x is int) and is_finite(x)


## Can this be opened? Asked before anything is built from it, so a strange file ends in a message and not in half a
## world.
static func sound(data: Variant) -> bool:
	return fault(data) == ""


## Why it cannot, in a few words for the log that name the key: "credits is nan". "" when it can. Also asked before a
## save is written, on a worker thread, so it looks at nothing but what it is given.
static func fault(data: Variant) -> String:
	if not data is Dictionary:
		return "no save"
	if not data.get("format") is int or data.format < 1 or data.format > Sim.FORMAT:
		return "format is %s" % [data.get("format")]
	for key in KINDS:
		if typeof(data.get(key)) != KINDS[key]:
			return "%s is %s" % [key, type_string(typeof(data.get(key)))]
	if data.format < 6 and (not data.get("amt") is PackedFloat32Array or data.amt.size() != 65536):
		return "amt is not the ground"
	if (
			data.format > 5
			and (not data.get("dug") is PackedByteArray or data.dug.size() % 6 or data.dug.size() > 65536 * 6)
	):
		return "dug is not what was dug"
	if data.format > 5 and not number(data.get("held")):
		return "held is %s" % [data.get("held")]
	if data.crew < 0 or data.crew >= Data.CREWS.size():
		return "crew is %d" % data.crew
	if not data.has("made"):
		return "made is missing"
	if data.format > 2 and not data.get("parts") is Dictionary:
		return "parts is missing"
	for key in SHAPES:
		if data.has(key) and typeof(data[key]) != SHAPES[key]:
			return "%s is %s" % [key, type_string(typeof(data[key]))]
	for key in NUMBERS:
		if not number(data.get(key)):
			return "%s is %s" % [key, data.get(key)]
	for key in MAYBE:
		if data.has(key) and not number(data[key]):
			return "%s is %s" % [key, data[key]]
	for key in data.storage:
		if not number(data.storage[key]):
			return "storage %s is %s" % [key, data.storage[key]]
	if data.has("rep") and (data.rep.size() != 4 or not data.rep.all(number)):
		return "rep is %s" % [data.rep]
	if data.level < 0 or data.level >= Data.PROPHECIES.size():
		return "level is %d" % data.level
	if data.claims.size() != Data.ERGS.size():
		return "claims has %d fields" % data.claims.size()
	return ""


## Holds a building this version does not know: a later build wrote it, though it kept our format.
static func strange(data: Dictionary) -> bool:
	var unknown := func(row):
		return row is Array and row.size() > 1 and row[1] is String and not Data.BUILDINGS.has(row[1])
	return data.get("buildings") is Array and data.buildings.any(unknown)
