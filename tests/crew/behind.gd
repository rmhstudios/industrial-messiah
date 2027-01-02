extends "res://tests/crew/along.gd"
## The host rides a serpent, the guest climbs up behind them, sits there for ten seconds and is shaken off in a hard turn. Then they will not
## have it any more, and stay.

var toasts := []
func _hear(m: String, d: Variant) -> void: if m == "toast": toasts.append(d[0])
func _said(what: String) -> bool: return toasts.any(func(q): return what in q)

func host(b) -> void:
	Net.message.connect(_hear); var s: Sim = b.sim; var p: Player = b.w.player; var g: int = b.friend(); var q: Sim.P = s.players[g]
	s.techs.hooks = true; s.gear["*"] = ["hooks"]; var c := Data.erg_center(0); await b.put_at(c); var w: Sim.Ent = s.serpents.spawn_worm(c, false, false, "brood"); w.pos = c; w.state = "circle"; w.t = 0.0; w.yaw = atan2(-c.x, -c.y); p.yaw = w.yaw;   # away from the plateau, which it cannot enter
	await b.until(func(): return b.w.ents.view.has(w.id), 3, "the serpent"); Net.send("mount", [w.id]); await b.until(func(): return p.worm == w.id, 3, "its back"); b.key(KEY_S, true)
	await b.wait(1.0); b.keep("way", [p.vpos, p.vyaw]); b.mark("worm"); await b.wait_mark("sits", 25); await _rides(b, g, w.id, func(): p.yaw += 0.15 * b.w.passed); b.ok(b.w.ents.view[w.id].spd < Data.VILLAGE.slow, "held back"); b.key(KEY_S, false); await b.wait(0.5)
	await b.until(func(): p.yaw = p.vyaw + 1.5; return q.on == 0, 8, "a hard turn to throw them"); await b.until(func(): return _said("shook"), 3, "the line about it"); b.ok(p.worm == w.id, "still on it"); b.key(KEY_S, true); await b.wait_mark("landed", 10); _same(b, 1.5)
	await b.until(func(): p.yaw = atan2(-p.vpos.x, -p.vpos.y); return absf(angle_difference(p.vyaw, p.yaw)) < 0.05 and b.w.ents.view[w.id].spd < Data.VILLAGE.slow, 8, "it to go straight on, slowly"); b.keep("way2", [p.vpos, p.vyaw]); b.mark("again"); await b.wait_mark("sits", 25); b.key(KEY_S, false); await b.until(func(): return not q.fair, 3, "the guest to opt out"); var t0: float = b.t; await b.until(func(): p.yaw = p.vyaw + 1.5; return b.t - t0 > 5.0, 8, "another hard turn"); b.ok(q.on == w.id, "who will not have it stays"); b.mark("stays")

func guest(b) -> void:
	Net.message.connect(_hear); var p: Player = b.w.player
	await b.wait_mark("worm", 30); await _flank(b, "way"); await _climb(b, "worm"); await _sits(b); await b.until(func(): return p.on == 0, 15, "to be thrown"); await b.until(func(): return p.tumbling, 1, "to fly"); await b.wait(0.1); b.ok("shook you off" in p.target.get("text", ""), "and told by whom: %s" % p.target.get("text", "")); await b.until(func(): return _said("shook"), 3, "the line about it"); await b.until(func(): return p.grounded and not p.tumbling, 8, "the ground"); b.mark("landed")
	await b.wait_mark("again", 10); await _flank(b, "way2"); await _climb(b, "worm"); Settings.v.pranked = false; Settings.fair.emit(); await b.wait_mark("stays", 20); b.ok(p.on != 0, "nothing throws who will not have it"); Settings.v.pranked = true; Settings.fair.emit()
## Beside the way the serpent takes, ahead of it.
func _flank(b, name: String) -> void: var l: Array = b.kept(name); var f := Vector2(-sin(l[1]), -cos(l[1])); await b.put_at(l[0] + f * 45.0 + Vector2(-f.y, f.x) * 8.0)
