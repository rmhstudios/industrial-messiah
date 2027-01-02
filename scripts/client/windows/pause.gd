extends Page
## The menu, and with `id` "journal" the journal that is opened from it.

var _tall := 0.0 ## how tall what was drawn last is


func size() -> Vector2:
	return Vector2(560, _tall)


func back() -> String:
	return "back" if id == "journal" else ""


func draw(c: Control) -> void:
	_tall = _journal(c) if id == "journal" else _pause(c)


func _go(quit: bool) -> void:
	if Net.keeper: # the world goes to somebody else or to the site first, and the window lives on meanwhile
		await Online.leave()
		if quit:
			hud.get_tree().quit()
		else:
			Net.failed.emit("")
		return
	var problem := Net.save_now()
	if problem != "" and not hud._sure:
		hud._sure = true
		hud.toast("Could not save: %s. Choose it again to leave without saving." % problem, "bad")
		return
	Net.stop(false)
	if quit:
		hud.get_tree().quit()
	else:
		Net.failed.emit("")


## Returns how tall it is. Four ways on, a row for the way out and one to tell of a problem, whatever there is in the world: more of its windows
## go into the journal, and what is about people into the crew.
func _pause(c: Control) -> float:
	hud._head(c, "Paused" if hud.frozen else "Menu")
	for entry in [
		["Return", hud.close, true],
		["Journal", hud.open.bind("journal")],
		["Crew", hud.open.bind("crew")],
		["Settings", hud.open.bind("settings")],
	]:
		var button := UI.button(entry[0], entry[1], entry.size() > 2, UI.LEAD)
		button.custom_minimum_size.y = 48
		c.add_child(button)
	c.add_child(UI.gap())
	c.add_child(
			_buttons(
					([["Save now", Net.save.bind(true)]] if Net.sim else [])
					+ [["Leave world", _go.bind(false)], ["Quit to desktop", _go.bind(true)]],
					UI.NOTE,
					40
			)
	)
	c.add_child(_buttons([["Report a problem", hud.open.bind("problem")]], UI.NOTE, 40))
	return 444.0


## What has been done here and what there is to look after: a button for each window of a feature, see `Feature.page`.
func _journal(c: Control) -> float:
	hud._head(c, "Journal")
	var entries := [["Deeds", hud.open.bind("deeds")]]
	for f: Feature in w.features.values():
		var entry := f.page()
		if entry:
			entries.append([entry[1], entry[2] if entry.size() > 2 else hud.open.bind(entry[0])])
	for i in range(0, entries.size(), 2):
		c.add_child(_buttons(entries.slice(i, i + 2)))
	return 100.0 + 56.0 * ceili(entries.size() / 2.0)
