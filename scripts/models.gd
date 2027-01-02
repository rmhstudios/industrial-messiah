class_name Models
## Where the models lie. Code, rows of data.gd and saves name a model by its id alone, "smelter" or "trim_smelter_2", and this finds
## its folder. A folder that belongs to one part of the game is named with it: "captains/nimrod".
## A new model goes into one of the folders of `FOLDERS`, under a name that none of them has yet. Nothing else has to be told.
const ROOT := "res://assets/models/"
## The folders whose models go by their names alone, by the alphabet. What a building is made of lies in buildings, its tiers in trims.
const FOLDERS := [
	"beasts",
	"buildings",
	"buildings/trims",
	"garden",
	"goods",
	"people",
	"temple",
	"things",
	"trophies",
	"vehicles",
	"visions",
]

static var _folder := _index()   ## name -> folder. Made when the script is loaded and only read after, so any thread may ask


## Where the file of a model lies. A name nobody knows gives a path where nothing lies.
static func path(name: String) -> String:
	var folder: String = _folder.get(name, "")
	var from_root := folder.path_join(name)
	return ROOT + from_root + ".glb"


static func has(name: String) -> bool:
	return ResourceLoader.exists(path(name))


## By the alphabet. Without a folder: all that go by their names alone. With one, such as "wear": what lies in it, as "wear/x".
static func names(folder := "") -> PackedStringArray:
	var r := PackedStringArray()
	if folder == "":
		for name: String in _folder:
			r.append(name)
	else:
		for name in _listed(folder):
			r.append(folder.path_join(name))
	r.sort()
	return r


static func _index() -> Dictionary:
	var r := {}
	for folder: String in FOLDERS:
		for name in _listed(folder):
			r[name] = folder
	return r


static func _listed(folder: String) -> PackedStringArray:
	var r := PackedStringArray()
	for file in ResourceLoader.list_directory(ROOT + folder):
		if file.ends_with(".glb"):
			r.append(file.get_basename())
	return r
