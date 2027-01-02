extends Page
## The others in the world, and what is done about them.


func size() -> Vector2:
	return Vector2(720 if _owner() else 600, (226 if Online.world else 170) + 52 * (w.st.players.size() - 1))


func back() -> String:
	return "back"


## The others, and whose voice you do not want to hear. It lasts until you leave.
func draw(c: Control) -> void:
	hud.header(c, "Crew")
	var more := [["Invite friends", hud.open.bind("invite")]]
	if hud.on_foot():
		more.append(["Your likeness", hud.open.bind("likeness")])
	if w.chief() and Data.RULES:
		more.append(["World rules", hud.open.bind("rules")])
	if Online.world:
		more.append(["Download this world", _download])
	for i in range(0, more.size(), 2 if Online.world else 3):
		c.add_child(_buttons(more.slice(i, i + (2 if Online.world else 3)), UI.NOTE))
	var others: Array = w.st.players.filter(func(p): return p[Rows.Crew.PEER] != w.my_id)
	var ids := others.map(func(p): return p[Rows.Crew.PEER])
	for player in others:
		var peer: int = player[Rows.Crew.PEER]
		var row := UI.h(14)
		row.custom_minimum_size.y = 40
		row.add_child(UI.label(player[Rows.Crew.NAME], UI.TEXT))
		var silent := UI.label("Voice off", UI.NOTE, UI.DIM)
		row.add_child(silent)
		var ping := UI.label("", UI.NOTE, UI.DIM)
		row.add_child(ping)
		row.add_child(UI.gap())
		var button := UI.button(
				"",
				func():
					Voice.mute(peer, not Voice.muted.has(peer))
					hud.run_live(),
		)
		button.custom_minimum_size.x = 110
		row.add_child(button)
		c.add_child(row)
		if _owner():
			if Net.sim:
				row.add_child(
						UI.button("Send away", func(): Net.sim.desk.call("kick", [peer, "The host sent you away"]))
				)
			if Online.who(peer) != "":
				var bar := UI.button("Ban", func(): pass)
				bar.pressed.connect(_bar.bind(bar, peer))
				row.add_child(bar)
		hud.live.append(
				func():
					silent.visible = not peer in Voice.ears
					var ms: int = Net.ping() if peer == 1 else Net.pings.get(peer, -1)
					ping.visible = ms >= 0
					ping.text = "%d ms" % ms
					button.text = "Unmute" if Voice.muted.has(peer) else "Mute",
		)
	var known := ids.map(Online.who) # whose account it is may come a moment later
	hud.live.append(
			func():
				var now: Array = w.st.players.filter(func(p): return p[Rows.Crew.PEER] != w.my_id).map(func(p): return p[Rows.Crew.PEER])
				if now != ids or now.map(Online.who) != known:
					hud.rebuild.call_deferred(),
	)


## The world as a file of one's own. Everybody who plays in it may have that, see `Online.download`.
func _download() -> void:
	UI.files(
			hud.root,
			FileDialog.FILE_MODE_SAVE_FILE,
			Saves.key(Online.world.get("name", "")),
			func(p): _download_to(p[0])
	)


func _download_to(p: String) -> void:
	var a: Dictionary = await Online.download(Online.world.get("id", ""), p)
	if hud.is_inside_tree():
		hud.toast(a.get("error", "World downloaded"), "bad" if a.has("error") else "good")


## The world we are in lives on the site and is ours.
func _owner() -> bool:
	return Online.world.get("mine", false)


## Asked once more before somebody is shut out for good.
func _bar(button: Button, peer: int) -> void:
	if not UI.sure(button, "Really?"):
		return
	button.disabled = true
	var answer: Dictionary = await Online.ban(Online.world.id, Online.who(peer), true)
	if answer.has("error"):
		hud.toast(answer.error, "bad")
	elif is_instance_valid(button):
		button.text = "Banned"
