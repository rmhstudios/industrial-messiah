extends Page
## The rules of the world, for who may change them.


func size() -> Vector2:
	return Vector2(562, 122 + 55 * (Data.RULES.size() + Data.MEASURES.size()))


func back() -> String:
	return "back"


func draw(c: Control) -> void:
	hud.header(c, "World rules")
	for k in Data.RULES:
		var r := UI.h(16)
		r.custom_minimum_size.y = 43
		r.add_child(UI.rule(k, UI.TEXT))
		r.add_child(UI.gap())
		r.add_child(UI.toggle(w.st.rules[k], _rule.bind(k)))
		c.add_child(r)
	for k in Data.MEASURES:
		c.add_child(
				UI.measure(
						k,
						w.st.rules.get(k, "usual"),
						func(v):
							_rule(v, k)
							hud.rebuild(),
						UI.TEXT
				)
		)


func _rule(on: Variant, k: String) -> void:
	Net.send("rule", [k, on])
	w.st.rules[k] = on # in this order: on the host both are the same dictionary
