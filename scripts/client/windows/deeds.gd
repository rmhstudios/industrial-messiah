extends Page
## Every deed, done or not.

func key() -> String: return "%d" % Settings.achievements.size()
func keeps() -> bool: return true

func draw(c: Control) -> void:
	var far := UI.h(16); far.add_child(Hud._count("%d of %d" % [Settings.achievements.size(), Data.ACHIEVEMENTS.size()])); far.add_child(UI.button("Beasts", hud.open.bind("beasts"))); hud._head(c, "Deeds", far); var g := UI.grid(3, 10); hud._scroll(c, g, Vector2(976, 520))
	hud._rows(Data.ACHIEVEMENTS.keys(), func(k):
		var d: Dictionary = Data.ACHIEVEMENTS[k]; var got: bool = Settings.achievements.has(k); var p := UI.card(12); p.custom_minimum_size = Vector2(310, 66); p.modulate.a = 1.0 if got else 0.78; var t := UI.v(2); p.add_child(t); t.add_child(UI.label(("✦  " if got else "") + (d.name if got or not d.has("secret") else "Hidden deed"), 15, UI.AMBER if got else UI.BONE, "body", 600)); if got or not d.has("secret"): t.add_child(UI.wrap(UI.label(d.desc, 13, UI.DIM), 280))
		g.add_child(p))
