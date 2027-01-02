extends Page
## How friends get in.

const OnlineScript := preload("res://scripts/online.gd")

var _tall := 0.0 ## how tall what was drawn last is
var _site := { open = 0, lock = "", busy = false } ## what was chosen for putting the world online


func size() -> Vector2:
	return Vector2(632, _tall)


func back() -> String:
	return "back"


func draw(c: Control) -> void:
	_tall = _invite(c)


## How friends get in, and how tall that page is. A world on the site has a code. One that is only here can be put
## there, or be open to the network at home. Addresses are nobody's business: only who typed one to get here sees it
## again.
func _invite(c: Control) -> float:
	hud.header(c, "Invite friends")
	if Online.world:
		var code: String = Online.world.get("code", "")
		var top := UI.h(14)
		top.custom_minimum_size.y = 44
		c.add_child(top)
		top.add_child(UI.label(code, UI.TITLE, UI.BONE, "body", 600))
		top.add_child(UI.gap())
		var copy := func():
			DisplayServer.clipboard_set(OnlineScript.link(code))
			hud.toast("Link copied", "good")
		top.add_child(UI.button("Copy link", copy, true, UI.TEXT))
		if Online.world.get("locked"):
			c.add_child(UI.label("They need the password too", UI.NOTE, UI.DIM))
		return 210.0 if Online.world.get("locked") else 175.0
	if Net.sim == null:
		var top := UI.h(14)
		top.custom_minimum_size.y = 44
		c.add_child(top)
		top.add_child(UI.label(Net.joined, UI.TITLE, UI.BONE, "body", 500))
		top.add_child(UI.gap())
		var copy := func():
			DisplayServer.clipboard_set(Net.joined)
			hud.toast("Address copied", "good")
		top.add_child(UI.button("Copy", copy, true))
		return 175.0
	var state := Account.state
	var tall := 270.0
	hud.live.append(
			func():
				if Account.state != state:
					hud.rebuild.call_deferred(),
	)
	if state == "in":
		var choose := func(i):
			_site.open = i
			hud.rebuild()
		_row(c, "Open to", UI.tabs(["Anyone with the code", "Everybody"], _site.open, choose))
		_row(c, "Password", _password(_site.lock, func(text): _site.lock = text))
		var button := UI.button("Put this world online", _go_online, true, UI.TEXT)
		c.add_child(button)
		var busy := UI.wrap(UI.label("", UI.NOTE, UI.DIM), 545)
		c.add_child(busy)
		tall = 360.0
		hud.live.append(
				func():
					button.disabled = _site.busy or Online.busy != ""
					busy.text = Online.busy if Online.busy != "" else "This one stays under Continue as it is now",
		)
		hud.live.back().call()
	elif state == "asking":
		_row(c, "Go on in your browser", UI.button("Cancel", Account.cancel))
	else:
		c.add_child(UI.button("Sign in with RMH Studios", Account.sign_in, true, UI.TEXT))
		var why: String = Account.error if Account.error != "" else "You get a code to send them"
		c.add_child(UI.wrap(UI.label(why, UI.NOTE, UI.DIM), 545))
		tall = 300.0
	c.add_child(UI.gap())
	if Net.online:
		_row(c, "Open to your network", UI.label("They find it under Worlds", UI.NOTE, UI.DIM))
		return tall
	var line := UI.h(10)
	var field: LineEdit = _password(Net.lock, func(text): Net.lock = text)
	field.placeholder_text = "No password"
	field.custom_minimum_size.x = 200
	line.add_child(field)
	var open_up := func():
		var problem := Net.open_up(int(Settings.profile.port), false)
		if problem != "":
			hud.toast(problem, "bad")
		hud.rebuild()
	line.add_child(UI.button("Open", open_up))
	_row(c, "Only your network", line)
	return tall


func _row(c: Control, title: String, control: Control) -> void:
	var line := UI.h(16)
	line.custom_minimum_size.y = 40
	line.add_child(UI.label(title, UI.NOTE))
	line.add_child(UI.gap())
	line.add_child(control)
	c.add_child(line)


func _password(text: String, typed: Callable) -> LineEdit:
	var field := UI.edit(text, "None", typed, 300)
	field.secret = true
	field.max_length = 60
	return field


## This world goes to the site, and we go after it.
func _go_online() -> void:
	if _site.busy or Online.busy != "":
		return
	_site.busy = true
	hud.run_live()
	var bad := Net.save_now()
	if bad != "":
		_site.busy = false
		hud.toast("Could not save: %s" % bad, "bad")
		hud.run_live()
		return
	var title: String = Net.sim.save_name if Net.sim.save_name != "" else "Expedition"
	var visibility: String = ["unlisted", "public"][_site.open]
	var answer: Dictionary = await Online.create(title, visibility, _site.lock, Net.save_name)
	if not answer.has("error"):
		answer = await Online.enter({ id = answer.world.id, password = _site.lock })
	if not hud.is_inside_tree():
		return
	_site.busy = false
	if answer.get("error", "") != "":
		hud.toast(answer.error, "bad")
	if hud.cur and hud.tab == "invite":
		hud.run_live()
