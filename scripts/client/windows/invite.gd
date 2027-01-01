extends Page
## How friends get in.

const OnlineScript := preload("res://scripts/online.gd")

var _tall := 0.0   ## how tall what was drawn last is

func size() -> Vector2: return Vector2(632, _tall)
func back() -> String: return "back"
func draw(c: Control) -> void: _tall = _invite(c)

## How friends get in, and how tall that page is. A world on the site has a code. One that is only here can be put there, or be open to the network at
## home. Addresses are nobody's business: only who typed one to get here sees it again.
var _site := {open = 0, lock = "", busy = false}
func _invite(c: Control) -> float:
	hud._head(c, "Invite friends"); var row := func(t: String, x: Control) -> void: var d := UI.h(16); d.custom_minimum_size.y = 40; d.add_child(UI.label(t, 15)); d.add_child(UI.gap()); d.add_child(x); c.add_child(d)
	if Online.world:
		var code: String = Online.world.get("code", ""); var l := UI.h(14); l.custom_minimum_size.y = 44; c.add_child(l); l.add_child(UI.label(code, 26, UI.BONE, "body", 600)); l.add_child(UI.gap()); l.add_child(UI.button("Copy link", func(): DisplayServer.clipboard_set(OnlineScript.link(code)); hud.toast("Link copied", "good"), true, 16))
		if Online.world.get("locked"): c.add_child(UI.label("They need the password too", 15, UI.DIM))
		return 210.0 if Online.world.get("locked") else 175.0
	if Net.sim == null:
		var l := UI.h(14); l.custom_minimum_size.y = 44; c.add_child(l); l.add_child(UI.label(Net._joined, 22, UI.BONE, "body", 500)); l.add_child(UI.gap()); l.add_child(UI.button("Copy", func(): DisplayServer.clipboard_set(Net._joined); hud.toast("Address copied", "good"), true)); return 175.0
	var state := Account.state; var tall := 270.0; var pw := func(t: String, f: Callable) -> LineEdit: var edit := UI.edit(t, "None", f, 300); edit.secret = true; edit.max_length = 60; return edit
	hud.live.append(func(): if Account.state != state: hud._rebuild.call_deferred())
	if state == "in":
		row.call("Open to", UI.tabs(["Anyone with the code", "Everybody"], _site.open, func(i): _site.open = i; hud._rebuild())); row.call("Password", pw.call(_site.lock, func(t): _site.lock = t))
		var b := UI.button("Put this world online", _go_online, true, 16); c.add_child(b); var busy := UI.wrap(UI.label("", 14, UI.DIM), 545); c.add_child(busy); tall = 360.0
		hud.live.append(func(): b.disabled = _site.busy or Online.busy != ""; busy.text = Online.busy if Online.busy != "" else "This one stays under Continue as it is now"); hud.live.back().call()
	elif state == "asking": row.call("Go on in your browser", UI.button("Cancel", Account.cancel))
	else:
		c.add_child(UI.button("Sign in with RMH Studios", Account.sign_in, true, 16)); c.add_child(UI.wrap(UI.label(Account.error if Account.error != "" else "You get a code to send them", 14, UI.DIM), 545)); tall = 300.0
	c.add_child(UI.gap())
	if Net.online: row.call("Open to your network", UI.label("They find it under Worlds", 14, UI.DIM)); return tall
	var n := UI.h(10); var e: LineEdit = pw.call(Net.lock, func(t): Net.lock = t); e.placeholder_text = "No password"; e.custom_minimum_size.x = 200; n.add_child(e); n.add_child(UI.button("Open", func(): var x := Net.open_up(int(Settings.profile.port), false); if x != "": hud.toast(x, "bad"); hud._rebuild()))
	row.call("Only your network", n); return tall
## This world goes to the site, and we go after it.
func _go_online() -> void:
	if _site.busy or Online.busy != "": return
	_site.busy = true; hud._live(); var bad := Net.save_now(); if bad != "": _site.busy = false; hud.toast("Could not save: %s" % bad, "bad"); hud._live(); return
	var a: Dictionary = await Online.create(Net.sim.save_name if Net.sim.save_name != "" else "Expedition", ["unlisted", "public"][_site.open], _site.lock, Net.save_name); if not a.has("error"): a = await Online.enter({id = a.world.id, password = _site.lock})
	if not hud.is_inside_tree(): return
	_site.busy = false; if a.get("error", "") != "": hud.toast(a.error, "bad")
	if hud.cur and hud.tab == "invite": hud._live()
