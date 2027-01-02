class_name Data
extends "res://scripts/data/guide.gd"
## Every number that shapes the game lives here.
## Each subject has its file in scripts/data, and each of those extends the one before it: a thing stands in one place only, and a file knows only what is below it.

static var VERSION := FileAccess.get_file_as_string("res://VERSION").strip_edges()   ## the file VERSION beside project.godot, which every export carries along. A release changes nothing but that
