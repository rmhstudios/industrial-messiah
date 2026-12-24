class_name Discord
extends Node
## Your Discord status, in detail, and invitations. See "Discord" in docs/NETWORKING.md.
## Discord only carries a short secret from the host to whoever accepts. Ours is the list of the host's addresses.

const GAME := "https://github.com/rmhstudios/industrial-messiah"; const ART := "https://raw.githubusercontent.com/rmhstudios/industrial-messiah/main/"
const GAP := 4.0   ## Discord takes five updates in twenty seconds
enum {OFF, STATUS, INVITES}
static var it: Discord   ## null when there is nothing to talk to
signal asked(who: Dictionary)   ## {id, name}: a friend wants to join
var main; var pipe; var me := ""; var _t := 0.0; var _said := ""; var _n := 0; var _began := int(Time.get_unix_time_from_system()); var _was_in := false; var _hello := false

static func app_id() -> String: var e := OS.get_environment("MESSIAH_DISCORD_ID"); return e if e != "" else str(ProjectSettings.get_setting("discord/application_id", ""))
static func on() -> bool: return it != null and it.pipe != null and it.pipe.ready()
static func invites() -> bool: return app_id() != "" and Settings.v.discord == INVITES

func _ready() -> void: it = self; Settings.changed.connect(_switch); _switch()
func _exit_tree() -> void: it = null; pipe = null
func _switch() -> void:
	if (Settings.v.discord != OFF) == (pipe != null): return
	if pipe: pipe = null; _said = ""; _hello = false; return
	pipe = DiscordPipe.open(app_id())
	if not OS.has_feature("editor") and not Settings.temp: DiscordPipe.register(app_id(), OS.get_executable_path())
func _process(dt: float) -> void:
	if pipe == null: return
	_t += dt; for t in pipe.take(): _heard(JSON.parse_string(t))
	if not pipe.ready(): _hello = false; _said = ""; return
	if not _hello: _hello = true; for e in ["ACTIVITY_JOIN", "ACTIVITY_JOIN_REQUEST"]: _say("SUBSCRIBE", {}, e)
	if _t < GAP: return
	var a := activity(); var s := JSON.stringify(a); if s == _said: _t = GAP - 1.0; return
	_t = 0.0; _said = s; _say("SET_ACTIVITY", {pid = OS.get_process_id(), activity = a})
func _say(cmd: String, args: Dictionary, evt := "") -> void:
	_n += 1; var d := {cmd = cmd, args = args, nonce = str(_n)}; if evt != "": d.evt = evt
	pipe.send(JSON.stringify(d))
func _heard(d: Variant) -> void:
	if not d is Dictionary or not d.get("data") is Dictionary: return
	match d.get("evt"):
		"READY": me = str(d.data.get("user", {}).get("username", ""))
		"ERROR": push_warning("Discord: %s" % d.data.get("message", ""))
		"ACTIVITY_JOIN": var at := Invite.read(str(d.data.get("secret", ""))); if at.size() > 0 and Settings.v.discord == INVITES: main.follow(at)
		"ACTIVITY_JOIN_REQUEST":
			var u: Dictionary = d.data.get("user", {}); var g = u.get("global_name"); if u.has("id") and can_invite(): asked.emit({id = str(u.id), name = str(g if g else u.get("username", "Someone")).left(32)})
func answer(id: String, yes: bool) -> void: if on(): _say("SEND_ACTIVITY_JOIN_INVITE" if yes else "CLOSE_ACTIVITY_REQUEST", {user_id = id})
func can_invite() -> bool: return Settings.v.discord == INVITES and Net.online and Net.party.at.size() > 0

# ---------------------------------------------------------------- what the status says
static func _fit(t: String) -> String: return t if t.length() <= 128 else t.left(127) + "…"
func activity() -> Dictionary:
	var w: World = main.world; if (w != null) != _was_in: _was_in = w != null; _began = int(Time.get_unix_time_from_system())
	var a := {type = 0, timestamps = {start = _began}, assets = {large_image = ART + "docs/discord/desert.jpg", large_text = "Industrial Messiah"}, instance = false}
	if w == null or w.st.is_empty(): a.details = "At the title screen"; a.buttons = [{label = "Get the game", url = GAME + "/releases"}]; return a
	var s := w.st; var d := doing(w); a.details = _fit(d[0]); a.state = _fit("%s, %s of the spice sold" % [Data.PROPHECIES[s.level].title, percent(s.ext / s.reserve)])
	a.assets.large_text = _fit("%s, %s spice left, ◎ %s" % ["1 building" if w.fac.all.size() == 1 else Data.fmt(w.fac.all.size()) + " buildings", Data.fmt(ceilf(s.reserve - s.ext)), UI.short(snappedf(s.credits, 100.0))]); a.assets.large_image = ART + "docs/discord/%s.jpg" % d[1]
	if d[2] != "": a.assets.small_image = ART + "assets/icons/%s.png" % d[2]; a.assets.small_text = _fit(d[3])
	if not Net.online: a.buttons = [{label = "Get the game", url = GAME + "/releases"}]; return a
	a.party = {id = Net.party.id, size = [maxi(1, s.players.size()), Data.MAX_PLAYERS]}   # Discord writes "(3 of 8)" behind the state
	if can_invite() and s.players.size() < Data.MAX_PLAYERS: a.secrets = {join = Net.write_invite()}; a.instance = true   # it shows either buttons or a way in, not both
	else: a.buttons = [{label = "Get the game", url = GAME + "/releases"}]
	return a
static func percent(f: float) -> String: return "0 %" if f <= 0.0 else "%s %%" % String.num(f * 100.0, 2 if f < 0.01 else (1 if f < 0.995 else 0))
## [what you are doing, large picture, small picture, its text]
static func doing(w: World) -> Array:
	var s := w.st; var p := w.player; var at := place(p.p2(), w.claims); var e: Dictionary = w.ents.view.get(p.vehicle, {})
	if s.raid and s.raid.get("state", "") != "warn": return ["Defending against %s, %d left" % [Data.HOUSES[s.raid.house].name, s.raid.n], "battle", "barracks", "Raids won: %d" % s.get("raids_won", 0)]
	if s.raid: return ["%s is on its way" % Data.HOUSES[s.raid.house].name, "battle", "barracks", "Raids won: %d" % s.get("raids_won", 0)]
	if p.dead: return ["Taken by the desert", "desert", "", ""]
	if p.worm: return ["Riding a sandworm %s" % at, "worm", "thumper", "Sandworm"]
	if e.get("kind", "") == "harvester": return ["Harvesting spice %s" % at, "harvester", "harvester", "Hopper %d of %d" % [snappedi(e.get("hopper", 0), 50), (Data.LEVIATHAN if e.sub == "leviathan" else Data.HARVESTER[2 if s.techs.has("harvester3") else (1 if s.techs.has("harvester2") else 0)]).cap]]
	if e.get("kind", "") == "thopter": return ["Flying %s" % at, "desert", "thopter", "Ornithopter"]
	if s.storm > 0.5: return ["Waiting out a sandstorm %s" % at, "desert", "", ""]
	if p.build != "": return ["Building %s" % at, "factory", p.build if ResourceLoader.exists("res://assets/icons/%s.png" % p.build) else "", Data.BUILDINGS[p.build].name]
	if s.ext >= s.reserve - 0.5: return ["Lissan al-Gaib. Not one grain is left", "desert", "statue", "Finished"]
	return ["Running the works %s" % at if at == "at the hub" else "On foot %s" % at, "factory" if at == "at the hub" else "desert", "", ""]
static func place(p: Vector2, _claims: Array) -> String:
	if p.length() < 110.0: return "at the hub"
	for i in Data.ERGS.size(): if p.distance_to(Data.erg_center(i)) < Data.ERGS[i].r * 1.15: return "in %s" % (("the " if Data.ERGS[i].name.begins_with("First") else "") + Data.ERGS[i].name)
	return "in the open desert"
