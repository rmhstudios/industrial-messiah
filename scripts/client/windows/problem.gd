extends Page
## What a player can send us, see `Report`. The title menu shows the same page.

var _choice := { save = false } ## whether the save of this world goes along


func size() -> Vector2:
	return Vector2(760, 640)


func back() -> String:
	return "back"


func draw(c: Control) -> void:
	hud.header(c, "Report a problem")
	var text := Report.text()
	var which := "this world" if Net.sim and Net.saves() else ""
	sheet(c, text, which, _choice, _hand_in.bind(text))


## Everything that is in the report, and the button that makes a file of it. `of`: whose save may go along, "" for none.
static func sheet(c: Control, text: String, of: String, choice: Dictionary, then: Callable) -> Button:
	var list := UI.v(0)
	c.add_child(UI.scroll(list, Vector2(680, 380)))
	lines(list, text)
	if of != "":
		var row := UI.h(16)
		row.custom_minimum_size.y = 40
		row.add_child(UI.label("Add the save of %s" % of, UI.NOTE))
		row.add_child(UI.gap())
		row.add_child(UI.toggle(choice.save, func(x): choice.save = x))
		c.add_child(row)
	c.add_child(UI.label("GitHub is public. Everybody can read what you attach there.", UI.NOTE, UI.AMBER))
	c.add_child(UI.gap())
	var button := UI.signed("export", "Save it and open GitHub", then, true)
	c.add_child(button)
	return button


## A piece a frame, so that the page opens at once.
static func lines(list: Control, text: String) -> void:
	var all := text.split("\n")
	var i := 0
	while i < all.size() and is_instance_valid(list):
		list.add_child(UI.wrap(UI.label("\n".join(all.slice(i, i + 40)), UI.NOTE), 650))
		i += 40
		await (Engine.get_main_loop() as SceneTree).process_frame


func _hand_in(text: String) -> void:
	var save := ""
	if _choice.save:
		var problem := Net.save_now() # as the world is now, with what went wrong in it
		if problem != "":
			hud.toast("Could not save: %s" % problem, "bad")
			return
		save = Saves.file(Net.save_name)
	var r := Report.pack(text, save)
	if r.has("error"):
		hud.toast("Could not write it: %s" % r.error, "bad")
		return
	hud.toast("Attach %s to the form" % r.at.get_file(), "good")
	Report.hand_in(r.at)
